import assert from 'node:assert/strict'
import crypto from 'node:crypto'
import {createRequire} from 'node:module'
const {createPetHouse}=createRequire(import.meta.url)('../Home/house.js')
const peers=[],queue=[],traffic=[];let now=1000000
function peer(index,open=true){
 const id=index.toString(16).padStart(20,'0').toUpperCase(),pub=crypto.randomBytes(32).toString('base64')
 const key=seed=>crypto.createHash('sha256').update(seed).digest()
 const io={hash:seed=>key(seed).toString('hex'),uuid:crypto.randomUUID,agree:other=>key([pub,other].sort().join(':')).toString('base64'),seal(seed,text){const iv=crypto.randomBytes(12),aes=crypto.createCipheriv('aes-256-gcm',key(seed),iv);return Buffer.concat([iv,aes.update(text),aes.final(),aes.getAuthTag()]).toString('base64')},open(seed,cipher){try{const bytes=Buffer.from(cipher,'base64'),aes=crypto.createDecipheriv('aes-256-gcm',key(seed),bytes.subarray(0,12));aes.setAuthTag(bytes.subarray(-16));return Buffer.concat([aes.update(bytes.subarray(12,-16)),aes.final()]).toString()}catch{return ''}}}
 const pet={name:'pet'+index,skin:'jelly',wear:0,mood:2,bond:4,balance:15,handle:index.toString(16).toUpperCase().padStart(12,'0')}
 const client={id,pub,pet,io,saved:[],events:[]};let machine
 client.boot=()=>{machine=createPetHouse({id,pub,open,wears:21,friends:client.saved},io);client.do('state');client.do('online',{value:true})}
 client.do=(type,fields={})=>{const {state,actions}=machine({type,now,pet,...fields});if(state)client.state=state;for(const action of actions){client.events.push(action);if(action.type==='save')client.saved=action.friends;if(action.type==='gate')open=action.open;if(action.type==='send'){queue.push(action);traffic.push(action)}}}
 client.boot();peers.push(client);return client
}
function flush(){let steps=0;while(queue.length){assert(++steps<1000);const wire=queue.shift();for(const client of peers)client.do('packet',{route:wire.route,cipher:wire.cipher})}}
function connect(first,second){first.do('add',{id:second.id});flush();assert(second.state.requests.some(item=>item.id===first.id));assert(!second.state.friends.some(item=>item.id===first.id));second.do('accept',{id:first.id});flush();assert(first.state.friends.some(item=>item.id===second.id));assert(second.state.friends.some(item=>item.id===first.id))}
const alice=peer(1),bob=peer(2),carol=peer(3),dave=peer(4,false)
assert(alice.state.open&&!dave.state.open)
connect(alice,bob);connect(alice,carol);bob.boot();assert.equal(bob.state.friends[0].id,alice.id)
dave.do('visit',{id:alice.id});flush();assert.equal(dave.state.away,null)
alice.do('invite',{id:bob.id});flush();assert.equal(bob.state.away.confirmed,true)
carol.do('visit',{id:alice.id});flush();assert.deepEqual(new Set(alice.state.guests),new Set([carol.id,bob.id]))
const count=(who,type)=>who.events.filter(action=>action.type===type).length
bob.do('punch');const strike=queue[0];flush();assert.equal(count(alice,'box'),1);assert.equal(count(bob,'credit'),1);assert.equal(count(carol,'box'),0)
queue.push(strike);flush();assert.equal(count(alice,'box'),1);bob.do('punch');flush();assert.equal(count(bob,'credit'),1)
bob.do('return');flush();assert.equal(bob.state.away,null);assert.deepEqual(alice.state.guests,[carol.id]);bob.do('punch');flush();assert.equal(count(alice,'box'),1)
alice.do('gate');flush();assert.equal(carol.state.away,null);assert(!alice.state.open&&!alice.state.guests.length);alice.boot();assert(!alice.state.open)
carol.do('visit',{id:alice.id});flush();assert.equal(carol.state.away,null);alice.do('gate');flush();bob.do('visit',{id:alice.id});flush();alice.do('kick',{id:bob.id});flush();assert.equal(bob.state.away,null)
carol.do('visit',{id:alice.id});flush();now+=46000;alice.do('tick');flush();assert.equal(alice.state.guests.length,0);assert.equal(carol.state.away,null)
bob.do('visit',{id:alice.id});flush();bob.do('online',{value:false});assert.equal(bob.state.away,null);now+=46000;alice.do('tick');flush();assert.equal(alice.state.guests.length,0)
alice.do('gate');for(const packet of traffic){assert.match(packet.route,/^(home|door)\/[a-f0-9]{64}$/);for(const client of peers)assert(!packet.cipher.includes(client.pet.name)&&!packet.route.includes(client.id))}
assert.equal(alice.saved.length,2);console.log('Friends: approval, persistence, closed door, simultaneous visits, scoped punch/score, return/kick, expiry, replay and privacy passed')
alice.do('gate');flush();for(const client of [bob,carol]){client.do('online',{value:true});client.do('visit',{id:alice.id});flush()}
for(let index=5;index<10;index++){const client=peer(index);connect(alice,client);client.do('visit',{id:alice.id});flush();assert.equal(!!client.state.away,index<9)}
assert.equal(alice.state.guests.length,6);alice.do('gate');flush();assert.equal(alice.state.guests.length,0)
assert(peers.filter(client=>client!==alice).every(client=>client.state.away===null));console.log('Six distinct guests, overflow and simultaneous door-close cleanup passed')
