// Deploy as separate Supabase Edge Function "hm-public-trades".
// Secret: HM_PUBLIC_DATA_SERVICE_KEY (decoded API key from data.go.kr).
// No service_role key used. Caller must be a HomeMate admin.
const PROD = "https://home-mate-web.omanbangja.workers.dev";
const url = Deno.env.get("SUPABASE_URL") || "";
const anon = Deno.env.get("SUPABASE_ANON_KEY") || "";
const key = Deno.env.get("HM_PUBLIC_DATA_SERVICE_KEY") || "";
const endpoint = "https://apis.data.go.kr/1613000/RTMSDataSvcAptTrade/getRTMSDataSvcAptTrade";
Deno.serve(async (req: Request) => {
 const origin = req.headers.get("Origin") || "";
 const cors = {"Access-Control-Allow-Origin":PROD,"Access-Control-Allow-Methods":"POST, OPTIONS","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Vary":"Origin"};
 const send=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{...cors,"Content-Type":"application/json; charset=utf-8","Cache-Control":"no-store"}});
 if(origin&&origin!==PROD)return send({error:"허용하지 않는 웹 출처"},403);
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors});
 if(req.method!=="POST")return send({error:"POST 요청만 허용"},405);
 const auth=req.headers.get("Authorization")||"";
 if(!/^Bearer \S+$/.test(auth))return send({error:"로그인 필요"},401);
 if(!url||!anon)return send({error:"서버 환경 미설정"},503);
 try {
  const raw=await req.text();
  if(raw.length>1000)return send({error:"잘못된 요청"},400);
  const parsed=JSON.parse(raw);
  const lawdCd=String(parsed.lawdCd||""),month=String(parsed.month||""),page=Number(parsed.page);
  if(!/^\d{5}$/.test(lawdCd)||!/^(19|20)\d{2}(0[1-9]|1[0-2])$/.test(month)||!Number.isInteger(page)||page<1||page>20)return send({error:"지역코드·계약년월·페이지 확인 필요"},400);
  const rpc=async(name:string)=>fetch(url+"/rest/v1/rpc/"+name,{method:"POST",headers:{"Authorization":auth,apikey:anon,"Content-Type":"application/json"},body:"{}",signal:AbortSignal.timeout(10000)});
  const admin=await rpc("hm_is_admin");
  if(!admin.ok||await admin.json()!==true)return send({error:"HomeMate 관리자 인증 필요"},403);
  if(!key)return send({error:"공공 API 서비스 키 미설정"},503);
  const quota=await rpc("hm_take_trade_quota");
  if(!quota.ok||await quota.json()!==true)return send({error:"일일 조회 한도에 도달했거나 설정을 확인해야 합니다."},429);
  const query=new URLSearchParams({serviceKey:key,LAWD_CD:lawdCd,DEAL_YMD:month,pageNo:String(page),numOfRows:"500"});
  const res=await fetch(endpoint+"?"+query.toString(),{signal:AbortSignal.timeout(15000),redirect:"error"});
  if(!res.ok)return send({error:"국토교통부 API 응답 오류("+res.status+")"},502);
  const xml=await res.text();
  if(xml.length>2_000_000||/<!DOCTYPE|<!ENTITY/i.test(xml)||!/<(?:response|OpenAPI_ServiceResponse)\b/i.test(xml))return send({error:"공공 API 응답 형식 오류"},502);
  const code=xml.match(/<resultCode>\s*([^<]+)\s*<\/resultCode>/i)?.[1]?.trim();
  if(!code||!["00","000","0"].includes(code))return send({error:"공공 API 결과 코드 확인 필요"},502);
  const total=xml.match(/<totalCount>\s*(\d+)\s*<\/totalCount>/i)?.[1];
  return send({xml,totalCount:total?Number(total):null,lawdCd,month,page,source:"국토교통부 실거래가 자료"});
 } catch { return send({error:"공공 API 요청 또는 응답 처리 실패. 설정과 요청을 확인하세요."},502); }
});
