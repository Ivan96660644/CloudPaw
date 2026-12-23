'use strict';
function createPetHouse(config,io){
 const me=config.id.toUpperCase(),pub=config.pub,skins=['jelly','ink','salary','milk','pup','frog','sheep'];
 const validID=value=>typeof value==='string'&&/^[A-F0-9]{20}$/.test(value);
 const validPub=value=>typeof value==='string'&&/^[A-Za-z0-9+/]{43}=$/.test(value);
 const token=value=>typeof value==='string'&&/^[a-f0-9-]{36}$/i.test(value);
 const validPet=pet=>pet&&typeof pet.name==='string'&&Array.from(pet.name).length>0&&Array.from(pet.name).length<=12&&skins.includes(pet.skin)&&Number.isInteger(pet.wear)&&pet.wear>=0&&pet.wear<config.wears&&Number.isInteger(pet.mood)&&pet.mood>=0&&pet.mood<5&&[pet.balance,pet.bond].every(value=>Number.isSafeInteger(value)&&value>=0&&value<=99999999)&&typeof pet.handle==='string'&&/^[A-F0-9]{12}$/.test(pet.handle);
 const friends=new Map(),incoming=new Map(),outgoing=new Map(),guests=new Map(),channels=new Map(),peerLinks=new Map(),seen=new Map(),closed=new Map();
 const bootstrap=id=>'home/'+io.hash('home.v1.'+id),mine=bootstrap(me);
 let gate=config.open!==false,online=false,away=null,lastPulse=0,lastPunch=-Infinity,now=0,pet=null,actions=[],dirty=false;
 const add=(type,fields={})=>actions.push({type,...fields}),notice=text=>add('notice',{text});
 function link(id,other){const cached=peerLinks.get(id);if(cached?.pub===other)return cached;const key=io.agree(other);if(!key)return null;const route=dst=>'door/'+io.hash('door.v1.'+key+'.'+dst),channel={id,pub:other,key,receive:route(me),send:route(id)};peerLinks.set(id,channel);return channel;}
 for(const friend of (Array.isArray(config.friends)?config.friends:[]).slice(0,128)){
   if(!validID(friend.id)||friend.id===me||!validPub(friend.pub)||!validPet(friend.pet))continue;
   const channel=link(friend.id,friend.pub);if(channel){friends.set(friend.id,friend);channels.set(channel.receive,channel);}
 }
 function remember(id,other,info){
   const old=friends.get(id);if(!validPet(info)||(old?old.pub!==other:friends.size>=128))return false;
   if(old&&JSON.stringify(old.pet)===JSON.stringify(info))return true;
   const channel=link(id,other);if(!channel)return false;
   friends.set(id,{id,pub:other,pet:info});channels.set(channel.receive,channel);dirty=true;add('save',{friends:[...friends.values()]});return true;
 }
 function transmit(route,key,id,kind,fields){if(!online)return;const cipher=io.seal(key,JSON.stringify({...fields,kind,from:me,to:id,mid:io.uuid(),at:now}));if(cipher)add('send',{route,cipher});}
 function intro(id,kind,fields){transmit(bootstrap(id),'entry.'+id,id,kind,fields);}
 function send(id,kind,session,fields={}){const friend=friends.get(id);if(!friend)return;const channel=link(id,friend.pub);if(channel)transmit(channel.send,channel.key,id,kind,{session,...fields});}
 function leave(){if(!away)return;closed.set(away.session,now);send(away.id,'home',away.session);away=null;dirty=true;}
 function drop(id,tell=true){const guest=guests.get(id);if(!guest)return;if(tell)send(id,'kick',guest.session);closed.set(guest.session,now);guests.delete(id);dirty=true;add('remove',{id});}
 function clear(){leave();for(const id of [...guests.keys()])drop(id);}
 function startTrip(id){
   if(!friends.has(id)||!gate||!online)return notice('请先开门，并确认双方已联网');
   if(away){if(away.id!==id)notice('先回家，再去下一位好友家吧');return;}
   away={id,session:io.uuid(),last:now,confirmed:false};lastPunch=-Infinity;dirty=true;send(id,'offer',away.session,{pet});
 }
 function openPacket(route,cipher){
   if(typeof cipher!=='string'||cipher.length>3600)return;
   const channel=channels.get(route),entry=route===mine;if(!entry&&!channel)return;
   let msg;try{msg=JSON.parse(io.open(entry?'entry.'+me:channel.key,cipher));}catch{return;}
   if(!msg||msg.to!==me||!validID(msg.from)||msg.from===me||(!entry&&msg.from!==channel.id)||!token(msg.mid)||!Number.isFinite(msg.at)||Math.abs(now-msg.at)>90000||seen.has(msg.mid)||seen.size>=4096)return;
   seen.set(msg.mid,now);const id=msg.from,known=friends.get(id);
   if(entry){
     if(!validPub(msg.pub)||!token(msg.request)||!validPet(msg.pet)||(known&&known.pub!==msg.pub))return;
     if(msg.kind==='request'){
       if(!gate||(!known&&(friends.size>=128||(!incoming.has(id)&&incoming.size>=16))))return;
       const old=incoming.get(id);if(old&&old.pub!==msg.pub)return;
       const item={id,pub:msg.pub,request:msg.request,pet:msg.pet,at:now};incoming.set(id,item);
       if(known)accept(id);else{dirty=true;if(!old)add('say',{text:'收到好友申请啦，在「找好友」里看看吧～'});}
     }else if(msg.kind==='welcome'){
       const pending=outgoing.get(id);if(!pending||pending.request!==msg.request)return;
       const channel=link(id,msg.pub);if(!channel||io.open(channel.key,msg.proof||'')!=='approved:'+msg.request)return;
       if(!remember(id,msg.pub,msg.pet))return;
       outgoing.delete(id);dirty=true;send(id,'confirm',msg.request,{pet});notice('已加入好友簿');
     }
     return;
   }
   if(!token(msg.session))return;
   if(msg.kind==='confirm'){
     const pending=incoming.get(id);if(!pending?.approved||pending.request!==msg.session||!validPet(msg.pet))return;
     if(remember(id,pending.pub,msg.pet)){incoming.delete(id);dirty=true;notice('已加入好友簿');}return;
   }
   if(!known)return;
   const guest=guests.get(id),host=away?.id===id&&away.session===msg.session,here=guest?.session===msg.session;
   if(msg.kind==='home'){closed.set(msg.session,now);if(here)drop(id,false);return;}
   if(msg.kind==='kick'){if(host){closed.set(msg.session,now);away=null;dirty=true;notice('已经回家啦');}return;}
   if(!gate){if(msg.kind==='offer'||msg.kind==='invite')send(id,'denied',msg.session);return;}
   if(msg.kind==='denied'){if(host){away=null;dirty=true;}notice('对方未开门、正在做客，或访客已满');return;}
   if(closed.has(msg.session))return;
   if(msg.kind==='invite'){if(away&&away.id!==id)send(id,'denied',msg.session);else startTrip(id);}
   if(msg.kind==='offer'&&validPet(msg.pet)){
     if(guest&&!here||!guest&&guests.size>=6){send(id,'denied',msg.session);return;}
     if(!here){remember(id,known.pub,msg.pet);guests.set(id,{id,session:msg.session,last:now,lastHit:-Infinity});add('arrive',{id,pet:msg.pet});dirty=true;}
     else guest.last=now;
     send(id,'arrived',msg.session,{pet});
   }
   if(msg.kind==='arrived'&&host&&validPet(msg.pet)){remember(id,known.pub,msg.pet);away.last=now;if(!away.confirmed){away.confirmed=true;dirty=true;notice('已到好友家，右键宠物可回家');}}
   if(msg.kind==='pulse'&&here){guest.last=now;send(id,'present',msg.session);}
   if(msg.kind==='present'&&host)away.last=now;
   if(msg.kind==='punch'&&here&&token(msg.strike)&&now-guest.lastHit>=650){guest.lastHit=now;add('box',{id});send(id,'landed',msg.session,{strike:msg.strike});}
   if(msg.kind==='landed'&&host&&token(msg.strike)&&away.strike===msg.strike){away.strike=null;add('credit',{handle:known.pet.handle});}
 }
 function accept(id){
   const item=incoming.get(id);if(!gate||!online||!item)return;
   const channel=link(id,item.pub);if(!channel)return;
   channels.set(channel.receive,channel);item.approved=true;item.at=now;dirty=true;
   intro(id,'welcome',{request:item.request,pub,pet,proof:io.seal(channel.key,'approved:'+item.request)});
 }
 function model(){return {open:gate,friends:[...friends.values()].map(({id,pet})=>({id,name:pet.name,skin:pet.skin,wear:pet.wear,balance:pet.balance,bond:pet.bond})),requests:[...incoming.values()].filter(item=>!item.approved).map(({id,pet})=>({id,name:pet.name})),guests:[...guests.keys()],away:away?{id:away.id,confirmed:away.confirmed}:null};}
 return event=>{
   now=event.now;pet=event.pet;actions=[];dirty=false;const id=String(event.id||'').trim().toUpperCase();
   if(event.type==='online'){online=event.value===true;if(!online){clear();outgoing.clear();}dirty=true;}
   if(event.type==='gate'){gate=!gate;if(!gate){clear();outgoing.clear();for(const item of incoming.values())if(!friends.has(item.id)){const channel=link(item.id,item.pub);if(channel)channels.delete(channel.receive);}incoming.clear();}add('gate',{open:gate});dirty=true;}
   if(event.type==='add'){
     if(!validID(id)||id===me)notice('请填写另一只宠物的 20 位 ID');
     else if(friends.has(id))notice('已经是好友，可直接邀请或去做客');
     else if(!online||!gate)notice('请先开门并连接中转');
     else if(outgoing.size<16&&friends.size<128){const request=io.uuid();outgoing.set(id,{request,at:now});intro(id,'request',{pub,request,pet});notice('申请已寄出，请好友在线打开「找好友」确认');}
   }
   if(event.type==='accept')accept(id);
   if(event.type==='decline'&&incoming.has(id)&&!incoming.get(id).approved){incoming.delete(id);dirty=true;}
   if(event.type==='invite'&&friends.has(id)){if(!online||!gate)notice('请先开门并联网');else if(guests.has(id))notice('好友已经在你家啦');else if(guests.size>=6)notice('客席已经坐满啦');else{send(id,'invite',io.uuid());notice('已邀请，对方在线且开门时会来做客');}}
   if(event.type==='visit')startTrip(id);
   if(event.type==='return')leave();
   if(event.type==='kick')drop(id);
   if(event.type==='punch'&&away?.confirmed&&online&&now-lastPunch>=700){lastPunch=now;away.strike=io.uuid();send(away.id,'punch',away.session,{strike:away.strike});add('swing');}
   if(event.type==='packet'&&online)openPacket(event.route,event.cipher);
   if(event.type==='tick'){
     for(const cache of [seen,closed])for(const [key,time] of cache)if(now-time>100000)cache.delete(key);
     for(const [key,item] of incoming)if(now-item.at>120000){if(!friends.has(key)){const channel=link(key,item.pub);if(channel)channels.delete(channel.receive);}incoming.delete(key);dirty=true;}
     for(const [key,item] of outgoing)if(now-item.at>120000){outgoing.delete(key);notice('好友申请未收到确认，请确认对方在线后重试');}
     if(away&&now-away.last>(away.confirmed?45000:15000)){leave();notice('对方暂时没有回应，宠物已回家');}
     for(const [key,guest] of guests)if(now-guest.last>45000)drop(key);
     if(away&&online&&now-lastPulse>=10000){lastPulse=now;send(away.id,away.confirmed?'pulse':'offer',away.session,away.confirmed?{}:{pet});}
   }
   if(event.type==='clear')clear();
   return {actions,state:dirty||event.type==='state'?model():null};
 };
}
if(typeof module!=='undefined')module.exports={createPetHouse};
