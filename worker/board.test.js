import {test} from "node:test"
import assert from "node:assert/strict"
import {readFileSync} from "node:fs"
import {Miniflare} from "miniflare"

test("board in isolated D1",async t=>{
  const mf=new Miniflare({modules:true,scriptPath:"index.js",d1Databases:["DB"],compatibilityDate:"2026-01-01"})
  t.after(()=>mf.dispose())
  const db=await mf.getD1Database("DB")
  await db.exec(readFileSync("schema.sql","utf8").replaceAll("\n"," ").replaceAll(";",";\n"))
  async function post(action,extra={},status=200){
    const res=await mf.dispatchFetch("https://test/board",{method:"POST",headers:{"Content-Type":"application/json"},
      body:JSON.stringify({user:"a".repeat(32),action,...extra})})
    const body=await res.json()
    assert.equal(res.status,status,JSON.stringify(body))
    return body.rows
  }
  assert.deepEqual(await post("list"),[])
  await post("add",{number:"a",url:"javascript:void(0)"},400)
  await post("add",{number:"a",url:"https://example.com/t"})
  await post("add",{number:"A"},409)
  await post("add",{number:"b"})
  const first=(await post("vote",{ticket:1}))[0]
  assert.equal(first.id,1)
  assert.ok(!("author" in first))
  assert.equal((await post("vote",{ticket:1}))[0].votes,1)
  assert.equal((await post("vote",{ticket:1,user:"b".repeat(32)}))[0].votes,2)
  await db.prepare("UPDATE ticket SET created=0").run()
  await post("vote",{ticket:1},410)
  assert.deepEqual(await post("list"),[])
  assert.equal((await mf.dispatchFetch("https://test/archive.xlsx")).status,404)
})
