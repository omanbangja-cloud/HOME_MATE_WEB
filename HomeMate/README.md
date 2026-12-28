# HomeMate 우리집 찾기 v1.0.1 (Cloudflare Worker)
PC 웹 우선 · 독립 프로젝트 · 2026-12-28

## 인프라
- Cloudflare Worker: home-mate-web
- GitHub: omanbangja-cloud/HOME_MATE_WEB, main 브랜치 (사용자 화면에서 연동 확인, 최종 배포 성공 미확인).
- 예상 운영 주소: https://home-mate-web.omanbangja.workers.dev/ (Cloudflare 도메인 탭에서 확인).
- 기존 SHOP-MATE Supabase 프로젝트, Google 인증 재사용. 기존 쇼핑 데이터 및 다른 Worker에는 변경 없음.
- 별도 Spring 서버, APK, AI API는 사용하지 않습니다.
- HomeMate 인증 세션 저장 키를 분리하여 SHOP-MATE 세션을 보호합니다.
- v1.0.0의 기능 및 브라우저 로컬 저장 형식은 유지합니다.

## 빠른 실행
web/index.html을 로컬 브라우저에서 직접 열거나, 압축 해제 폴더에서 `python -m http.server 8080 --directory web` 후 http://localhost:8080/ 실행.
로그인이나 DB 초기 설치 없이 가상 데이터로 사용 가능합니다. 인터넷 연결 없이도 가상/로컬 자료 검색은 가능하지만 외부 Supabase 연결 모듈과 계정 인증은 인터넷이 필요합니다.

## GitHub 연동 Cloudflare 자동 배포
1. 압축을 해제하고 web/, supabase/, tests/, wrangler.jsonc, README.md가 저장소 루트에 위치하도록 HOME_MATE_WEB main 브랜치에 커밋합니다. 압축파일 자체 또는 통합 상위 폴더를 올리지 않습니다.
2. Cloudflare home-mate-web > 설정 > 빌드에서 저장소 omanbangja-cloud/HOME_MATE_WEB, 브랜치 main, 루트 /, 빌드 명령 공란, 배포 명령 npx wrangler deploy를 확인합니다.
3. wrangler.jsonc의 name이 Cloudflare Worker 이름 home-mate-web과 정확히 같아야 합니다. assets.directory는 ./web으로 고정되어 있습니다.
4. 이 이후 main 브랜치에 새 커밋이 들어오면 Cloudflare 자동 빌드·배포가 시작됩니다.
5. 기존 GitHub Pages용 .github/workflows/pages.yml은 새 패키지에 포함하지 않았습니다. 기존 저장소에서 그 워크플로가 남아있으면, GitHub Pages 배포를 중지하고 싶을 경우에만 별도로 제거하세요.
6. 도메인 탭에서 실제 운영 주소를 확인합니다. 예상 주소와 다르면 web/config.js의 appUrl을 실제 HTTPS 주소로 수정합니다.
7. 이번 작업에서 원격 GitHub 커밋, Cloudflare 배포 실행, OAuth/DB 라이브 검증은 하지 않았습니다.

## 공용 Supabase 초기 설치
1. 기존 SHOP MATE Supabase 프로젝트에서 SQL Editor를 열고 supabase/001_homemate.sql을 검토 후 실행합니다.
2. SQL은 hm_catalog, hm_user_state, hm_releases 세 테이블을 추가합니다. 기존 데이터에 대한 DROP, UPDATE, DELETE 없음. 같은 이름의 테이블이 이미 있다면 충돌 여부를 먼저 점검하세요.
3. Authentication → URL Configuration → Redirect URLs에 실제 HomeMate 주소(후행 / 포함)를 추가합니다. 기존 Shop Mate URL 및 Site URL은 유지합니다.
4. 기존 Google OAuth 설정을 그대로 사용합니다. OAuth 인증은 실제 배포 URL에서 테스트합니다.
5. 실제 운영 주소를 Supabase Redirect URLs에 추가한 뒤 Google 로그인 후 데이터 · 설정 메뉴에서 내 설정 클라우드 저장/불러오기를 시험합니다.
6. 다른 계정으로 로그인해 상대 홈메이트 설정을 조회할 수 없는지 RLS를 점검합니다.
7. 사이트와 DB의 라이브 연결은 이 패키지 제작 환경에서 실행하지 않았습니다.

## 데이터 정책
- 예시 단지와 가격은 전부 가상이며 실제 매물로 사용하지 않습니다.
- 기본 화면은 가상 데이터 모드입니다. 데이터·설정 메뉴에서 직접 가져온 자료 또는 공용 DB를 고릅니다.
- 직접 가져오기: 출처·기준일이 포함된 JSON 배열, 최대 10,000건/5MB. 실제 데이터만 넣으세요.
- 공용 DB의 hm_catalog에는 재사용 권한이 있는 매물·단지 정보만 저장합니다. 공개 조회 테이블이므로 개인 임차인 정보 등 개인정보는 삽입하지 않습니다.
- 가격 단위: 억원, 면적 단위: 공급평(전용면적 아님), 거리: 실제 도보 분. 모르는 도보 거리는 null.
- 경매/공매 가격은 최저입찰가로만 취급합니다. 가격 관련 적합도 점수에 경매/공매를 적용하지 않습니다. 권리관계와 총 취득비용은 별도 원자료 확인이 필요합니다.
- 자동 실거래가·실시간 호가·법원경매 API 수집, 실제 통학구역 연동 및 내장 지도는 아직 미구현. 주소가 있는 데이터는 상세에서 외부 지도 링크 사용 가능.
- 적합도 = 확인된 항목의 점수 가중평균, 자료 확인율 = 확인된 항목 비중의 합 / 전체 비중. 정렬은 미확인 가중치를 포함하는 보수적인 계산으로 적용. 이 점수는 수익률, 시세 적정성, 학군의 질, 법률적 안전성 평가가 아닙니다.
- 클라우드 동기화는 사용자가 저장/불러오기 버튼을 누를 때만 수행됩니다. 로컬에서 가져온 매물 자체는 클라우드 개인 설정에 업로드하지 않습니다. 관심·비교·임장 메모는 로그인 후 선택적으로 동기화됩니다.
- 공개 배포 전에 서비스 운영에 맞는 개인정보처리방침/이용약관 및 실제 연동 점검을 완료하세요.

## 예시 JSON 형식
```json
[
  {
    "id": "원자료의_매물_식별자",
    "name": "확인된 단지명",
    "region": "서울 양천구",
    "price": 8.2,
    "area": 34,
    "units": 1850,
    "school": null,
    "park": null,
    "transit": null,
    "type": "일반매매",
    "source": "실제 데이터 출처명",
    "asOf": "2026-12-28",
    "sourceUrl": "",
    "address": "",
    "note": ""
  }
]
```
위 JSON은 형식만을 보여주는 가상 사례입니다. 정확한 원자료 없이는 실제 목록에 넣지 마세요.

## 다음 단계 (v1.1+)
국토교통부 실거래 및 공동주택 기본정보 연동, 실제 단지 식별키와 매핑, 학교/통학구역·지도 연동, 허용된 데이터 출처의 경매·공매 연동, 데이터 갱신 로그 및 알림. 별도 서버 없이 필요한 외부 API 키를 Supabase Edge Functions Secrets로 보호하되 SHOP MATE 함수명과 분리합니다.

## 검증 기록
- Node 문법 검사 및 핵심 함수 단위 테스트: 통과 (tests/unit.cjs).
- 브라우저 자동 검증 스크립트: tests/smoke.cjs. 제작 환경에는 실행 가능한 Chromium 바이너리가 없어 UI 테스트를 완료하지 못했습니다. 실제 배포 및 OAuth/DB RLS 검증은 미실시입니다.
- Chromium 및 Playwright 설치 환경에서 로컬 HTTP 서버를 띄운 다음 `node tests/smoke.cjs` 실행. 브라우저 경로가 별도라면 CHROMIUM_PATH 환경변수 설정.
