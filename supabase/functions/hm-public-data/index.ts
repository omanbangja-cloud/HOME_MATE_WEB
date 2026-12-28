import {makeRequest,projectResponse} from "./adapter.mjs";
const PROD="https://home-mate-web.omanbangja.workers.dev";
const su=Deno.env.get("SUPABASE_URL")||"",anon=Deno.env.get("SUPABASE_ANON_KEY")||"";
const secret=(name)=>Deno.env.get(name)||"";
Deno.serve(async req=>{
 const cors={"Access-Control-Allow-Origin":PROD,"Access-Control-Allow-Methods":"POST, OPTIONS","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Vary":"Origin","Cache-Control":"no-store"};
 const send=(obj,status=200)=>new Response(JSON.stringify(obj),{status,headers:{...cors,"Content-Type":"application/json; charset=utf-8"}});
 if(req.headers.get("Origin")&&req.headers.get("Origin")!==PROD)return send({error:"허용하지 않는 웹 출처"},403);
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors});
 if(req.method!=="POST")return send({error:"POST만 허용"},405);
 const auth=req.headers.get("Authorization")||"";
 if(!/^Bearer \S+$/.test(auth))return send({error:"로그인 필요"},401);
 if(!su||!anon)return send({error:"서버 설정 확인 필요"},503);
 try{
  const rpc=async name=>{const r=await fetch(su+"/rest/v1/rpc/"+name,{method:"POST",headers:{Authorization:auth,apikey:anon,"Content-Type":"application/json"},body:"{}",signal:AbortSignal.timeout(8000)});return r.ok&&(await r.json())===true};
  if(!await rpc("hm_is_admin"))return send({error:"HomeMate 관리자만 조회 가능"},403);
  const raw=await req.text();if(raw.length>2048)return send({error:"요청 크기 초과"},400);
  let body;try{body=JSON.parse(raw)}catch{return send({error:"잘못된 JSON"},400)}
  if(body?.service==="status")return send({publicKeyConfigured:!!secret("HM_PUBLIC_DATA_SERVICE_KEY"),neisKeyConfigured:!!secret("HM_NEIS_API_KEY"),note:"키 등록 여부만 표시합니다. 서비스 승인과 실제 성공은 각 조회에서 확인합니다."});
  let spec;try{spec=makeRequest(body)}catch(e){return send({error:e.message},400)}
  const key=secret(spec.secret);if(!key)return send({error:spec.secret+" 서버 비밀키 등록 필요"},503);
  if(!await rpc("hm_take_trade_quota"))return send({error:"공공 API 공통 일일 20회 조회 한도 또는 권한 확인"},429);
  spec.params.set(spec.keyName,key);
  // Use only fixed HTTPS endpoints and refuse redirects; never return raw upstream errors or keys.
  const r=await fetch(spec.endpoint+"?"+spec.params.toString(),{signal:AbortSignal.timeout(15000),redirect:"error",headers:{Accept:"application/json"}});
  if(!r.ok)return send({error:"제공기관 HTTP "+r.status+" — 승인·일시 장애 확인"},502);
  const text=await r.text();if(text.length>2_000_000)return send({error:"응답 크기 초과"},502);
  let payload;try{payload=JSON.parse(text)}catch{return send({error:"JSON 응답이 아닙니다. 서비스 승인·요청 규격 확인"},502)}
  try{return send(projectResponse(spec.service,payload,new Date(Date.now()+9*3600000).toISOString().slice(0,10),String(body.region||"").slice(0,100)))}catch(e){return send({error:e.message},502)}
 }catch{return send({error:"공공 API 요청 실패. 연결 또는 제공기관 상태를 확인하세요."},502)}
});
