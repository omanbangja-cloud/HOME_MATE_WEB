// Fixed official endpoints; never accept caller URLs, arbitrary query keys, or secrets.
const API="https://apis.data.go.kr";
export const SERVICES=Object.freeze({
  complex_list:{url:API+"/1613000/AptListService4/getSigunguAptList4",source:"국토교통부 공동주택 단지 목록",doc:"https://www.data.go.kr/data/15057332/openapi.do"},
  complex_base:{url:API+"/1613000/AptBasisInfoServiceV6/getAphusBassInfoV6",source:"국토교통부 공동주택 기본 정보",doc:"https://www.data.go.kr/data/15058453/openapi.do"},
  complex_detail:{url:API+"/1613000/AptBasisInfoServiceV6/getAphusDtlInfoV6",source:"국토교통부 공동주택 상세 정보",doc:"https://www.data.go.kr/data/15058453/openapi.do"},
  schools:{url:"https://open.neis.go.kr/hub/schoolInfo",source:"나이스 교육정보 개방포털 학교기본정보",doc:"https://open.neis.go.kr/portal/mainPage.do"},
  onbid:{url:API+"/B010003/OnbidRlstListSrvc2/getRlstCltrList2",source:"한국자산관리공사 온비드 공매 목록",doc:"https://www.data.go.kr/data/15157207/openapi.do"}
});
const str=(v,max=150)=>String(v??"").trim().slice(0,max);
const num=v=>{if(v==null||str(v)==="")return null;const n=Number(String(v).replace(/,/g,""));return Number.isFinite(n)&&n>=0?n:null};
const pick=(r,...keys)=>{for(const k of keys){if(r[k]!=null&&str(r[k])!=="")return r[k]}return null};
const asArray=x=>Array.isArray(x)?x:x&&typeof x==="object"?[x]:[];
const dt=v=>{let s=str(v,30);if(/^\d{8}$/.test(s))s=s.slice(0,4)+"-"+s.slice(4,6)+"-"+s.slice(6);return /^\d{4}-\d{2}-\d{2}$/.test(s)?s:""};
const fail=msg=>{throw Error(msg)};
export function makeRequest(body){
 if(!body||typeof body!=="object"||Array.isArray(body)||!Object.hasOwn(SERVICES,body.service))fail("지원하지 않는 데이터 서비스");
 const s=body.service, service=SERVICES[s], p=new URLSearchParams(), page=Number(body.page??1);
 if(!Number.isInteger(page)||page<1||page>100)fail("페이지는 1~100");
 if(s==="complex_list"){if(!/^\d{5}$/.test(str(body.regionCode,10)))fail("시군구 코드 5자리 필요");p.set("sigunguCode",body.regionCode);p.set("pageNo",String(page));p.set("numOfRows","100")}
 if(s==="complex_base"||s==="complex_detail"){const c=str(body.complexCode,20);if(!/^A\d{8,12}$/.test(c))fail("단지코드 입력 필요");p.set("kaptCode",c)}
 if(s==="schools"){const edu=str(body.eduCode,5);if(!/^[A-Z]\d{2}$/.test(edu))fail("교육청 코드 확인");p.set("Type","json");p.set("pIndex",String(page));p.set("pSize","100");p.set("ATPT_OFCDC_SC_CODE",edu);p.set("SCHUL_KND_SC_NM","초등학교");if(body.schoolName)p.set("SCHUL_NM",str(body.schoolName,60))}
 if(s==="onbid"){const prov=str(body.province,30);if(!prov||! /^[가-힣\s]+$/.test(prov))fail("시도 이름 필수");const district=str(body.district,50);if(district&&!/^[가-힣\s]+$/.test(district))fail("시군구 이름 확인");const max=num(body.budget);if(max===null||max<=0||max>300)fail("최대 입찰가 0~300억원");p.set("pageNo",String(page));p.set("numOfRows","100");p.set("resultType","json");p.set("prptDivCd","0007,0010,0005,0002,0003,0006,0008,0011,0013");p.set("pvctTrgtYn",body.privateSale==="Y"?"Y":"N");p.set("dspsMthodCd","0001");p.set("lctnSdnm",prov);if(district)p.set("lctnSggnm",district);p.set("lowstBidPrcEnd",String(Math.floor(max*100000000)));if(body.keyword)p.set("onbidCltrNm",str(body.keyword,60))}
 return {service:s,endpoint:service.url,params:p,keyName:s==="schools"?"KEY":s==="complex_detail"?"ServiceKey":"serviceKey",secret:s==="schools"?"HM_NEIS_API_KEY":"HM_PUBLIC_DATA_SERVICE_KEY"};
}
export function projectResponse(service,json,asOf,region=""){
 if(!Object.hasOwn(SERVICES,service))fail("지원하지 않는 서비스");
 let rows,total=null,meta=SERVICES[service];
 if(service==="schools"){
  if(json?.RESULT?.CODE==="INFO-200")return {service,source:meta.source,sourceUrl:meta.doc,asOf,total:0,rows:[]};
  const items=json?.schoolInfo;if(!Array.isArray(items))fail("나이스 응답 형식 또는 인증 설정 확인");
  const head=items.find(x=>Array.isArray(x?.head))?.head||[],code=head.find(x=>x.RESULT)?.RESULT?.CODE;
  if(code!=="INFO-000")fail("나이스 응답 코드 확인");
  total=num(head.find(x=>x.list_total_count!=null)?.list_total_count);rows=asArray(items.find(x=>Array.isArray(x?.row))?.row);
 }else{
  const res=json?.response;const code=str(res?.header?.resultCode,10);if(!["00","000","0"].includes(code))fail("공공데이터 이용 승인·서비스키 또는 응답 코드 확인"+(/^[A-Z0-9-]{1,10}$/.test(code)?" ("+code+")":""));
  const b=res?.body;if(!b||typeof b!=="object")fail("응답 본문 형식 확인");
  total=num(b.totalCount);rows=asArray(b.items?.item??b.item??b.items);
 }
 rows=rows.slice(0,100).map(r=>{
  if(service==="schools")return {schoolCode:str(r.SD_SCHUL_CODE),eduCode:str(r.ATPT_OFCDC_SC_CODE),name:str(r.SCHUL_NM),region:str(r.ORG_RDNMA).split(/\s+/).slice(0,2).join(" ")||str(r.LCTN_SC_NM),address:str(r.ORG_RDNMA,250),level:str(r.SCHUL_KND_SC_NM)};
  if(service==="onbid")return {propertyId:str(r.cltrMngNo),conditionId:str(r.pbctCdtnNo),name:str(pick(r,"onbidCltrNm","cltrNm")),address:str(pick(r,"lctnLotnoAddr","lctnAddr","ldnmAddr","rnmadr","lctnRoadNmAddr","lctnSdnm"),250),usage:str(pick(r,"cltrUsgSclsCtgrNm","cltrUsgMclsCtgrNm")),bidPriceWon:num(pick(r,"lowstBidPrc","lowstBidPrcAmt")),appraisalWon:num(r.apslEvlAmt),buildingM2:num(r.bldSqms),bidEnd:str(pick(r,"bidEndDtm","bidPrdEndDtm")),failedCount:num(pick(r,"usbdNft","usbdCnt"))};
  const address=str(pick(r,"doroJuso","kaptAddr","kaptAddrRoad"),250);
  const parkingA=num(pick(r,"kaptdPcnt","kpCnt")),parkingB=num(pick(r,"kaptdPcntU","kpCntU"));
  return {complexCode:str(r.kaptCode),name:str(r.kaptName),region:str(r.kaptAddr).split(/\s+/).slice(0,2).join(" ")||address.split(/\s+/).slice(0,2).join(" ")||str(region),address,units:num(pick(r,"kaptdaCnt","kaptDaCnt")),buildings:num(r.kaptDongCnt),completionDate:dt(r.kaptUsedate),parking:parkingA!=null&&parkingB!=null?parkingA+parkingB:null,playground:str(pick(r,"welfareFacility","kaptdWelfare"),300)};
 }).filter(r=>service==="schools"?r.schoolCode&&r.name:service==="onbid"?r.propertyId&&r.name:r.complexCode&&(r.name||service==="complex_detail"));
 return {service,source:meta.source,sourceUrl:meta.doc,asOf,total,rows};
}
