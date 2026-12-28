import webpush from "npm:web-push@3.6.7";
import {createClient} from "npm:@supabase/supabase-js@2";
const db=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const push=db.from("nb4_push");
const origin="https://nb4-worship.onrender.com";
function reply(data:unknown,status=200){
 return Response.json(data,{status,headers:{"Access-Control-Allow-Origin":origin,"Cache-Control":"no-store"}});
}
async function value(id:string){
 const {data}=await push.select("payload").eq("id",id).maybeSingle().throwOnError();
 return data?.payload;
}
async function keys(){
 const key=await value("vapid");
 if(key)return key;
 await push.upsert({id:"vapid",payload:webpush.generateVAPIDKeys()},{ignoreDuplicates:true}).throwOnError();
 return await value("vapid");
}
async function dispatch(){
 const now=Date.now();
 const day=new Date(now-5*3600000).toISOString().slice(0,10);
 const {data:rows}=await db.from("nb4_content").select("id,data")
 .eq("data->>kind","event").eq("data->>date",day).throwOnError();
 const ids=new Set(rows!.map(r=>r.id));
 for(const {data:e,id} of rows!){
  if(id.startsWith("schedule:")&&ids.has(id.slice(9)))continue;
  if(!["Publicado","Pendiente"].includes(e.status)||!e.time)continue;
  const due=Date.parse(day+"T"+e.time+":00-05:00")-7200000;
  if(!Number.isFinite(due)||now<due||now>=due+900000)continue;
  const tag=id.replace(/^schedule:/,"")+":"+due;
  const tracks=e.status==="Publicado"?e.items:[];
  const songs=tracks.length?(await db.from("nb4_content").select("id,data").eq("data->>kind","song").in("id",tracks).throwOnError()).data!:[];
  const body=tracks.map((i:string)=>songs.find(s=>s.id===i)?.data.title).filter(Boolean).join(" · ").slice(0,700);
  const payload=JSON.stringify({id:tag,title:e.title+" · "+e.time,body:body||"NB4 Worship"});
  const {publicKey,privateKey}=await keys();
  const {data:subs}=await push.select("id,payload").like("id","sub:%").throwOnError();
  for(const sub of subs!){
   const receipt="sent:"+tag+":"+sub.id;
   const {error}=await push.insert({id:receipt,payload:{}});
   if(error)continue;
   try{
    await webpush.sendNotification(sub.payload,payload,{TTL:3600,timeout:5000,vapidDetails:{subject:origin,publicKey,privateKey}});
   }catch(err){
    if([404,410].includes(err.statusCode))await push.delete().eq("id",sub.id);
    else await push.delete().eq("id",receipt);
   }
  }
 }
 await push.delete().like("id","sent:%").lt("created_at",new Date(now-86400000*3).toISOString());
}
Deno.serve(async req=>{
 try{
 const path=new URL(req.url).pathname.split("/").pop();
 if(path==="send"&&req.method==="POST"){
  const secret=await value("cron");
  if(!secret?.token||req.headers.get("x-nb4-cron")!==secret.token)return reply({},403);
  await dispatch();return reply({ok:true});
 }
 if(req.headers.get("origin")!==origin)return reply({},403);
 if(path==="key"&&req.method==="GET")return reply({publicKey:(await keys()).publicKey});
 if(path==="subscribe"&&req.method==="POST"){
  const raw=await req.text();
  if(raw.length>4096)return reply({},400);
  const {endpoint,keys:k}=JSON.parse(raw);
  const u=new URL(endpoint);
  if(u.protocol!=="https:"||u.port||u.username||u.password||
    !/^(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|([a-z0-9-]+\.)?web\.push\.apple\.com|[a-z0-9-]+\.notify\.windows\.com)$/.test(u.hostname)
    || !/^[\w-]{87}$/.test(k?.p256dh)|| !/^[\w-]{22}$/.test(k?.auth))return reply({},400);
  const bytes=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(endpoint));
  const id="sub:"+Array.from(new Uint8Array(bytes)).join("-");
  await push.upsert({id,payload:{endpoint,keys:{auth:k.auth,p256dh:k.p256dh}}},{ignoreDuplicates:true}).throwOnError();
  return reply({ok:true});
 }
 return reply({},404);
 }catch{return reply({},500)}
});