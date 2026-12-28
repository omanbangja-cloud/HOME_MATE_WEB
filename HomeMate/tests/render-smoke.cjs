// Lightweight render-path test, not a browser/layout test.
const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict"),path=require("node:path");
const els=new Map(),forms={complexFilter:{q:"",units:"1000"},tradeFilter:{region:"",name:"",area:""},dealFilter:{pct:"5",all:true},fundForm:{price:"8",cash:"3",loan:"4",rate:"4",years:"30",fees:"0.2",income:"500",other:""},auctionCalc:{bid:"5",tax:"0",repair:"0",move:"0",rights:"",reference:""},ruleForm:{name:"내 조건",region:"양천구",budget:"10",area:"26",units:"1000"},importAdvanced:{kind:"listings",source:"",asOf:"2026-12-28",sourceUrl:"",file:"",replace:false},apiTrade:{code:"",region:"",month:"",page:"1"}};
function el(id){if(!els.has(id)){let item={id,innerHTML:"",textContent:"",value:"",classList:{add(){},remove(){},toggle(){}},elements:Object.fromEntries(Object.entries(forms[id]||{}).map(([k,v])=>[k,{value:typeof v==="boolean"?"":v,checked:typeof v==="boolean"?v:false}])),querySelectorAll:()=>[],querySelector:()=>({disabled:false}),insertAdjacentHTML(_where,html){this.innerHTML+=html},scrollIntoView(){},showModal(){this.open=true},close(){this.open=false},replaceChildren(){},onclick:null,onsubmit:null};els.set(id,item)}return els.get(id)}
const context={console,URL,HMCore:require("../web/advanced-core.js"),localStorage:{getItem:()=>null,setItem:()=>{}},document:{getElementById:el,querySelectorAll:()=>[],querySelector:()=>null,addEventListener:()=>{},createElement:()=>el("new"),head:{appendChild(){}}},history:{replaceState(){}},location:{hash:"#region"},setTimeout:()=>1,clearTimeout:()=>{},confirm:()=>true,crypto:{randomUUID:()=>"test-uuid"},FormData:class{constructor(f){this.f=f}*[Symbol.iterator](){for(let [k,x] of Object.entries(this.f.elements))yield[k,x.value]}}};
context.window=context;context.addEventListener=()=>{};
const ctx=vm.createContext(context);
for(let f of ["app.js","advanced.js"])vm.runInContext(fs.readFileSync(path.join(__dirname,"../web",f),"utf8"),ctx,{filename:f});
const screens={complexes:"아파트 단지 탐색",trades:"실거래가 추이",region:"지역 비교",school:"학교 · 통학 분석",map:"지도 탐색",deals:"급매 후보 비교",auctions:"경매 · 공매 탐색",funding:"매수 자금 계산기",alerts:"맞춤 알림",data:"데이터 관리 · 연동"};
for(let [page,title] of Object.entries(screens)){vm.runInContext("go("+JSON.stringify(page)+")",ctx);assert.ok(el("main").innerHTML.includes(title),page);assert.ok(!el("main").innerHTML.includes("NaN"),page)}
vm.runInContext('showDetail("demo:d1")',ctx);assert.match(el("detailBody").innerHTML,/추가 검토 정보/);
assert.match(el("fundOutput").innerHTML,/월 원리금/);
assert.match(el("auctionCalcOut").innerHTML,/총 비용 미확정/);
console.log("PASS: 10 new page render paths, detailed property extension, financing result and auction unknown-cost warning (mock DOM).");
