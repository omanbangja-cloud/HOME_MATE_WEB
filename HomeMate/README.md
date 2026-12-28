# HomeMate 우리집 찾기 v2.1.0 — PC 웹
2026-12-28 · Cloudflare Workers · 기존 SHOP-MATE Supabase · AI API 미사용

## v2.1.0 공공 API 통합
- 운영 DB 관리자 인증 확인 완료. 기존 2.0.0 기능과 사용자 데이터 유지.
- 기존 실거래 API 외 별도 hm-public-data Edge Function: K-apt 시군구 단지목록, 단지 기본·상세, 나이스 초등학교, 온비드 부동산 매각 목록. JWT, HomeMate 관리자 RPC, 고정 HTTPS 주소·파라미터 검증, 20회/일 공통 한도. 외부 응답에서 지정된 항목만 반환. API 요청에 키를 브라우저에서 전달하지 않음.
- 운영 Supabase Edge Function Secrets: HM_PUBLIC_DATA_SERVICE_KEY (data.go.kr 디코딩 인증키), HM_NEIS_API_KEY (나이스 발급 키). 실제 키는 저장소 또는 채팅으로 전달하지 않음. 신청/승인은 각 서비스별 필요.
- 실거래 https://www.data.go.kr/data/15126469/openapi.do · 단지목록 https://www.data.go.kr/data/15057332/openapi.do · 단지 기본·상세 https://www.data.go.kr/data/15058453/openapi.do · 온비드 https://www.data.go.kr/data/15157207/openapi.do · 학교 https://open.neis.go.kr/portal/mainPage.do
- 데이터 관리 하단 통합 조회: 키 설정 확인, 조회 조건, 결과 미리보기 및 로컬 저장/JSON 다운로드. 공용 DB 저장은 기존 관리자 버튼 별도. 단지 코드를 조회 후 기본·상세 조회. 공매는 후보 미리보기 및 JSON 다운로드만 지원(건물면적과 공급면적 혼동 방지).
- 전국초중등학교위치표준데이터 https://www.data.go.kr/data/15021148/standard.do : CSV 다운로드 후 학교 자료로 가져오기(출처 입력). 학교 ID, 주소·학교급·기준일·좌표 항목 지원. 학교 배정/도보 경로 자동 확정하지 않음.
- 법원경매·민간 호가: 공식 또는 계약된 데이터의 재사용 권한 확인 필요. 자동 크롤링, 일괄 스케줄링, 실제 외부 데이터 수집은 아직 적용하지 않음.
- 005_release_2_1_0.sql은 버전 등록만 수행. 외부 조회는 인증키·권한·실제 응답 검증 필요. tests/api-integrations.cjs는 모의 응답 테스트.
 
## 통합 패치
- 기존 8 사용자 유형, 맞춤 검색, 추천 가중치, 관심, 비교, 임장, Google 인증 및 개인 설정 유지. 기존 로컬 저장 키 유지.
- 신규 메뉴 10개: 아파트 단지, 신고 실거래가, 지역 비교, 학교·통학, 지도, 급매 후보, 경매·공매, 자금 계산, 맞춤 알림, 데이터 관리.
- 매물·실거래·단지·학교 자료 분리. 가상 자료, 직접 제공 자료, 공용 DB 모드 구분.
- 실거래 해제 표시 제외, 월별 중위가격·건수, 단지/전용면적 필터. 실거래 기록은 현재 매물이나 호가가 아님.
- 급매 가격 차이는 비교 가격·출처·일자·유형·양쪽 전용면적(차이 3m² 이내) 확인 시만 표시. 동일 단지/층/수리 등 원자료 별도 확인.
- 경매 최저입찰가와 실제 총 비용 분리. 입찰 비용·확인 체크리스트, 인수비용 미확인이면 총 비용 미확정. 법률 안전 판정 또는 낙찰가 추천 없음.
- 자금 계산: 현금, 대출·금리·기간·사용자 입력 기타비용에 따른 원리금 균등 가정. 세금/규제/대출 승인/공식 DSR을 계산하지 않음.
- JSON·UTF-8 CSV 데이터 등록, 국토부 거래 XML/실거래 API 어댑터, 출처 링크, 처리 로그, 데이터 내보내기.
- 확인된 좌표로 Leaflet/OpenStreetMap 지도 표시, 주소 기반 외부 지도. 좌표 자동 지오코딩, 통학 경로 및 학교 배정 자동 판정 없음. 타일 정책 준수, 일괄 다운로드 없음, 최대 500핀.
- 로컬 알림은 현재 자료 검사; 서버 알림은 공용 DB 신규/가격 하락 시 기록(004 SQL과 서버 조건 등록 필요). 푸시·SMS·메일 미연동.
- 관리자 공개 데이터 조회·등록/갱신 권한 분리. 개인 설정과 알림은 사용자별 RLS.

## GitHub & Cloudflare
- 저장소 omanbangja-cloud/HOME_MATE_WEB, main.
- Worker home-mate-web, 예상 주소 https://home-mate-web.omanbangja.workers.dev/
- 저장소 루트 / 에 wrangler.jsonc와 web/ 위치. Cloudflare 빌드 명령 공란, 배포 명령 npx wrangler deploy.
- 기존 중복 HomeMate/ 폴더가 있을 경우 이번 패치는 동일 소스를 두 경로에 반영. 운영 권장 루트는 /.
- 버전 확인: /version.json. GitHub 커밋 후 Cloudflare 대시보드에서 실제 빌드 성공 여부 확인.
- 로컬: web/index.html 직접 열거나 python -m http.server 8080 --directory web. 외부 연결이 없더라도 예시/로컬 자료 탐색 가능.

## 공용 Supabase 초기 설정
- 2026-12-28 운영 SHOP_MATE 프로젝트에 002~004 통합 마이그레이션 적용 완료 (20261228074026, homemate_v2_backend_and_alerts). 기존 프로젝트의 001 테이블은 유지하고 5개 테이블을 추가했다. 운영 프로젝트에서는 001~004를 다시 수동 실행할 필요 없음.
- hm_private 내부 함수는 Data API에 공개하지 않으며, public RPC는 security invoker로 연결. 모든 HomeMate 테이블 RLS 활성화.
- 운영 DB에서 관리자/일반 사용자 권한, 타 사용자 알림 격리, 신규 매물 및 가격 하락 서버 이벤트를 롤백 테스트로 확인. 관리자 계정 영구 부여 여부는 관리자가 별도 승인·확인.
- hm-public-trades 서버 함수 v1 배포 완료(JWT 검증 활성화). 실거래 자료 호출에는 별도 공공 API 서비스 키 등록 필요. Google OAuth 리디렉션 설정 및 실제 브라우저 로그인 검증은 별도로 확인.
- 다음은 새 환경 또는 복구 환경 초기 설치 절차다.
1. 처음인 경우 supabase/001_homemate.sql 실행 (이미 v1 설치했으면 생략).
2. supabase/003_homemate_v2.sql 실행 (hm_dataset, hm_admin_users, 실거래 API 한도/권한, 기존 hm_catalog 관리자 쓰기 권한).
3. supabase/004_homemate_alerts.sql 실행 (서버 알림 조건, 이벤트, hm_catalog에만 적용되는 트리거).
4. Authentication → URL Configuration → Redirect URLs에 HomeMate의 실제 운영 HTTPS 주소 추가(후행 / 포함). 기존 SHOP-MATE URL과 Site URL 유지.
5. 실제 Google 로그인 계정 UUID 검증 후 003 하단 주석의 관리자 등록 SQL 실행. 자동 관리자 부여 없음.
6. 관리자/일반 사용자와 다른 사용자 접근 차단 등 RLS 실제 환경 테스트.
7. 승인된 원자료를 데이터 관리에서 가져온 후 공용 DB 저장 버튼으로 등록/갱신. 공용 DB에 개인정보 등록 금지.
8. 공용 DB 모드에서 알림 조건을 등록 후 서버 조건 등록 버튼을 눌러 서버에 저장. 새로운 자료가 등록될 때 서버 알림 이벤트 생성. 기존 자료는 로컬 확인 기능 사용.

## 실제 실거래 API 활성화
공식 API: https://www.data.go.kr/data/15126469/openapi.do
REST: https://apis.data.go.kr/1613000/RTMSDataSvcAptTrade/getRTMSDataSvcAptTrade
- 데이터포털 API 이용 신청 후 발급 받은 디코딩 방식 서비스 키를 Supabase Edge Function Secrets의 HM_PUBLIC_DATA_SERVICE_KEY에 등록. 비밀 키를 채팅/GitHub/브라우저에 넣지 않음.
- supabase/functions/hm-public-trades/index.ts 를 Supabase Dashboard 또는 CLI (supabase functions deploy hm-public-trades)로 독립 함수 배포. 기존 Shop-mate 함수에 변경 없음.
- 사용자 JWT와 HomeMate 관리자 여부 확인, KST 날짜 기준 관리자별 20회/일, 페이지당 500건 제한.
- 데이터 관리에서 법정동 앞 5자리, 동일 지역명, 계약년월 YYYYMM, 페이지 번호 입력. 결과는 로컬에 저장되어 검토 후 공용 DB 등록 가능. 응답 스키마 및 유효 서비스 키는 실제 환경에서 검증 필요. API 고유 거래 ID 부재 시 동일 거래 식별은 근사치.
- 공식 API XML 파일도 실거래 유형으로 등록 가능 (지역 코드·지역명·기준일 입력).
- 법정동 코드 https://www.code.go.kr/ ; K-apt 단지 자료 https://www.data.go.kr/data/15073271/fileData.do ; 학교알리미 https://www.schoolinfo.go.kr/
- K-apt XLSX 자료를 UTF-8 CSV로 저장 후 단지 등록. 단지코드, 단지명, 시도, 시군구, 세대수, 사용승인일, 동수, 총주차대수 지원.
- 공식 실거래 CSV 일부 항목(시군구, 단지명, 전용면적(㎡), 계약년월, 계약일, 거래금액(만원), 해제사유발생일) 지원. 헤더 첫 줄.
- 법원경매·온비드·매매 호가: 재사용 허용 자료를 직접 등록. 외부 사이트 무단 크롤링 미구현.
- 실제 매물/학교 배정/지도 좌표/API 키가 준비되기 전에는 실제 추천을 제공한다고 주장하지 않음.

## 데이터 형식
데이터 관리에서 종류별 빈 JSON 서식 다운로드. 출처와 기준일을 필수 기입.
- 매물: id/name/region/type(일반매매,급매,경매,공매)/price(억원)/area(공급평)/source/asOf. 미확인 거리·시설은 null. 경매 price는 최저입찰가.
- 실거래: id/name/region/contractDate/exclusiveM2(전용 m²)/price(억원)/source/asOf. cancelled=true는 추이에서 제외.
- 단지: id/name/region/source/asOf; units/parking/completionDate/schoolWalk 등 선택. 배정 확인은 근거 포함.
- 학교: id/name/region/source/asOf; level/students/classes/lat/lon 선택.
- 출처는 데이터 제공자의 실제 자료·기준일; 직접 가져온 자료의 사실 자체를 자동 인증하지 않음.
- 공개 catalog/dataset에 점유자·임대차 개인정보를 등록하지 않음. 최대 10,000건/종류, 브라우저 저장공간 제한. 초과 시 자료를 줄여 공용 DB로 운용.
- 내보내기 JSON은 종류별 배열로 분리하여 다시 가져오기 가능.
- 실제 서비스 공개 전 개인정보처리방침 및 운영 정책, 지도 제공 조건을 확인.

## 테스트
node tests/unit.cjs
node tests/advanced-unit.cjs
node tests/render-smoke.cjs
세 번째는 mock DOM 렌더 경로 검사이며 실제 브라우저 테스트가 아님.
tests/smoke.cjs는 설치된 Chromium/Playwright와 로컬 HTTP 서버에서 실행할 UI 테스트.
tests/db-rollback-smoke.sql: 기존 인증 계정이 2개 이상 있는 테스트/검토 환경에서 관리자 권한, RLS 격리, 알림 트리거를 확인한다. 임시 관리자·규칙·매물·이벤트는 예외 서브트랜잭션으로 롤백된다(이벤트 ID 시퀀스에 빈 번호가 생길 수 있음).
운영 DB 마이그레이션/권한·알림 롤백 테스트, Edge Function 배포 및 기존 웹 커밋의 Cloudflare 빌드 성공 확인. 실제 브라우저 화면·OAuth·공공 API 서비스 키를 이용한 외부 조회는 아직 미검증.
