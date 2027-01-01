let youtubeApi;
window.nb4Length = async id => {
  if (!/^[a-zA-Z0-9_-]{11}$/.test(id)) return 0;
  if (!youtubeApi) youtubeApi=new Promise(resolve=>{
    window.onYouTubeIframeAPIReady=()=>resolve(true);
    const tag=document.createElement('script');
    tag.src='https://www.youtube.com/iframe_api';
    tag.onerror=()=>resolve(false);
    document.head.append(tag);
  });
  if(!await Promise.race([youtubeApi,new Promise(resolve=>setTimeout(()=>resolve(false),6000))]))return 0;
  return new Promise(resolve=>{
    const box=document.createElement('div');
    box.style='position:fixed;bottom:12px;right:12px;z-index:9000;width:min(320px,95vw);height:200px;background:black';
    const target=document.createElement('div');
    box.append(target);document.body.append(box);
    let timer,player,done=false;
    function finish(value){
      if(done)return;
      done=true;clearInterval(timer);player?.destroy();box.remove();resolve(value);
    }
    setTimeout(()=>finish(0),8500);
    player=new YT.Player(target,{videoId:id,width:'100%',height:200,playerVars:{origin:location.origin,playsinline:1},
      events:{onError:()=>finish(0),onReady:e=>{
        timer=setInterval(()=>{const n=Math.round(e.target.getDuration());if(n>0)finish(n)},150);
      }}});
  });
};
window.nb4TestNotification=async ()=>{
 if(!('Notification' in window)||!navigator.serviceWorker)
   return 'Este navegador no admite avisos. En iPhone, abre la web desde su icono en Inicio.';
 if(Notification.permission!=='granted'&&await Notification.requestPermission()!=='granted')
   return 'Permite las notificaciones en los ajustes de este dispositivo.';
 const reg=await navigator.serviceWorker.ready;
 await reg.showNotification('NB4 Worship · Prueba',{
   body:'Solo este dispositivo recibe esta notificación.',tag:'nb4-test',
   icon:'/icons/Icon-192.png',vibrate:[200,100,200]
 });
 return 'ok';
};
const service='https://fwwjylcjtudozrenzcdw.supabase.co/functions/v1/nb4';
window.nb4Reminders=async enabled=>{
 if(!('PushManager'in window)||!('Notification'in window)||!navigator.serviceWorker)return 'En iPhone añade la web a Inicio y ábrela desde su icono.';
 if(enabled&&await Notification.requestPermission()!=='granted')return 'Permite notificaciones en los ajustes del navegador.';
 const reg=await navigator.serviceWorker.ready;
 let sub=await reg.pushManager.getSubscription();
 if(!enabled){if(sub)await sub.unsubscribe();return 'ok'}
 const res=await fetch(service+'/key').catch(()=>null);
 if(!res?.ok)return 'El servicio de recordatorios web aún no está disponible.';
 const {publicKey}=await res.json();
 if(!sub)sub=await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:publicKey});
 const result=await fetch(service+'/subscribe',{method:'POST',body:JSON.stringify(sub)});
 if(!result.ok)throw Error();
 return 'ok';
};
