import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {createContext,runInContext} from 'node:vm'

const source=readFileSync(new URL('../main.swift',import.meta.url),'utf8')
const [,releaseVersion]=source.match(/^let releaseVersion = "(\d+\.\d+\.\d+)"$/m)
const script=source.match(/<script>\n(const s=\\#\(json\),[\s\S]*?)<\/script>/)[1]
const state={menu:true,counts:[0,0],releaseVersion}
const menu={},messages=[]
const context=createContext({document:{querySelector:()=>menu,getElementById:id=>['name','kind'].includes(id)?{}:null},
  webkit:{messageHandlers:{cat:{postMessage:message=>messages.push(message.id)}}}})
runInContext(script.replace('\\#(json)',JSON.stringify(state)),context)
const [,click,hint]=menu.innerHTML.match(/<button [^>]*onclick="([^"]+)"><i>⟳<\/i>检查更新<em>([^<]+)<\/em><\/button>/)
assert.equal(hint,'v'+releaseVersion)
runInContext(click,context)
assert.deepEqual(messages,[208])
assert(source.includes('state["releaseVersion"]=releaseVersion'))
assert(source.includes('add("检查更新…",208)') && source.includes('case 208: checkRelease(manual:true)'))
console.log('Right-click update shows v'+releaseVersion+' and dispatches the shared manual check')
