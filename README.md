# 📝 Blog Writer

> Claude Code를 래핑한 네이버 블로그 포스팅 자동 생성기

API 키 설정 없이 **Claude Code 하나로** 동작합니다.

---

## 구조

```
blog-writer/
├── CLAUDE.md         ← 블로그 작성 지침 (수정은 여기만)
├── blog-writer.sh    ← 입력 수집 후 claude에 넘기는 래퍼
└── README.md
```

---

## 사전 조건

```bash
npm install -g @anthropic-ai/claude-code
claude login   # 최초 1회만
```

---

## 설치 및 실행

```bash
git clone https://github.com/YOUR_USERNAME/blog-writer.git
cd blog-writer
chmod +x blog-writer.sh
./blog-writer.sh
```

---

## 실행 예시

```
  리뷰 종류를 선택하세요:
    1) 🍜  맛집 (음식점)
    2) ☕  카페
    3) 📦  제품 리뷰
    4) 🏞️  장소 / 여행지

  번호 입력 (1-4): 1
  업체 / 제품 이름: 보배반점 봉담점
  메인 키워드: 봉담2지구 맛집
  위치 / 주소: 경기도 화성시 봉담읍 장등2길 6-16
  추가 정보: 영업 11:00~21:00, 4주년 10% 할인
  개인 경험: (입력 후 빈 줄로 완료)
  결과를 파일로 저장할까요? (y/n): y
```

---

## 품질 기준

| 항목 | 기준 |
|------|------|
| 글자수 (공백 제외) | 1,500자 이상 |
| 이모지 | 정확히 4개 |
| 키워드 반복 | 6회 이상 |
| (사진) 마커 | 맛집/카페 10개↑, 제품/장소 7개↑ |

---

## 지침 수정

`CLAUDE.md`만 수정하면 됩니다. 코드는 건드릴 필요 없어요.

---

## 요구사항

- Node.js 16+
- Python 3 (이모지 카운트용, 없어도 나머지 동작)
- Claude Code (`npm install -g @anthropic-ai/claude-code`)
