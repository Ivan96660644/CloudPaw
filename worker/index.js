const reply = (data,status=200) => Response.json(data,{status,headers:{"Cache-Control":"no-store"}})
const fail = (error,status=400) => reply({error},status)

function field(value="",limit) {
  if(typeof value!=="string" || value.length>limit || /[\x00-\x08\x0b\x0c\x0e-\x1f]/.test(value))
    throw new Error("invalid field")
  return value.trim()
}

export default {
  async fetch(req,{DB}) {
    if(new URL(req.url).pathname!=="/board" || req.method!=="POST") return fail("未找到",404)
    if(!req.headers.get("content-type")?.startsWith("application/json")) return fail("仅支持 JSON",415)
    if(Number(req.headers.get("content-length"))>24576) return fail("内容太长",413)
    let data,user,values
    try {
      const body=await req.arrayBuffer()
      if(body.byteLength>24576) return fail("内容太长",413)
      data=JSON.parse(new TextDecoder().decode(body))
      user=field(data.user,80)
      if(user.length<16) return fail("缺少宠物 ID")
      if(data.action==="add"){
        const number=field(data.number,64),url=field(data.url,2048)
        if(!number) return fail("请填写工单号")
        if(url){
          const u=URL.parse(url)
          if(!u || !/^https?:\/\//i.test(url) || u.username || u.password || /\s/.test(url))
            return fail("请填写完整的 HTTP 或 HTTPS 地址")
        }
        values=[number,field(data.title,100),field(data.note,1500),url]
      }
    } catch {return fail("工单格式或长度不正确")}
    const hash=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(user))
    const voter=Array.from(new Uint8Array(hash,0,8),n=>n.toString(16).padStart(2,"0")).join("")
    const now=Math.floor(Date.now()/1000), cutoff=now-15*86400
    try {
      if(values){
        const added=await DB.prepare(`INSERT INTO ticket(number,title,note,url,created,author)
          SELECT ?,?,?,?,?,? WHERE NOT EXISTS(SELECT 1 FROM ticket WHERE number=? AND created>?)`)
          .bind(...values,now,voter,values[0],cutoff).run()
        if(!added.meta.changes) return fail("这张工单已在榜，请直接投票",409)
      } else if(data.action==="vote"){
        if(!Number.isSafeInteger(data.ticket)||data.ticket<1) return fail("无效工单")
        const result=await DB.prepare(`INSERT OR IGNORE INTO vote
          SELECT id,?,? FROM ticket WHERE id=? AND created>?`).bind(voter,now,data.ticket,cutoff).run()
        if(!result.meta.changes && !await DB.prepare("SELECT id FROM ticket WHERE id=? AND created>?").bind(data.ticket,cutoff).first())
          return fail("这张工单已经下榜",410)
      } else if(data.action!=="list") return fail("无效操作")
      const {results:rows}=await DB.prepare(`SELECT t.id,number,title,note,url,created,count(v.voter) AS votes,
        coalesce(max(v.voter=?),0) AS voted FROM ticket t LEFT JOIN vote v ON t.id=v.ticket
        WHERE created>? GROUP BY t.id ORDER BY votes DESC,max(v.at) DESC,t.id DESC`).bind(voter,cutoff).all()
      return reply({rows,now})
    } catch {return fail("工单服务暂时不可用",503)}
  }
}
