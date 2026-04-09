#!/usr/bin/env bash
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#  Blog Writer — Claude Code 래퍼
#  버전: 2.1
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

set -euo pipefail

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
RESET='\033[0m'

# ── 유틸 함수 ──────────────────────────

print_line() { echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"; }

ask() {
  # bash/zsh 모두 호환되는 read 래퍼
  local prompt="$1" varname="$2"
  printf "  %s" "$prompt"
  read -r "$varname" < /dev/tty
}

count_chars() {
  # 공백·줄바꿈 제외 글자수 (한글 포함 멀티바이트 정확히 셈)
  echo "$1" | tr -d ' \n\r\t' | wc -m | tr -d ' '
}

count_emoji() {
  # macOS(BSD grep)·Linux(GNU grep) 모두 호환
  echo "$1" | python3 -c "
import sys, unicodedata
text = sys.stdin.read()
count = sum(1 for c in text if unicodedata.category(c) in ('So','Sm') or ord(c) > 0x1F300)
print(count)
" 2>/dev/null || echo "?"
}

count_keyword() {
  # -F: fixed string (특수문자 regex 해석 방지)
  echo "$1" | grep -F -o "$2" 2>/dev/null | wc -l | tr -d ' '
}

count_photos() {
  echo "$1" | grep -F -o "(사진)" 2>/dev/null | wc -l | tr -d ' '
}

# ── 배너 ───────────────────────────────

echo ""
echo -e "${GREEN}╔════════════════════════════════════╗${RESET}"
echo -e "${GREEN}║${RESET}  ${BOLD}📝 Blog Writer v2.1${RESET}                 ${GREEN}║${RESET}"
echo -e "${GREEN}║${RESET}  ${CYAN}네이버 블로그 자동 생성기${RESET}            ${GREEN}║${RESET}"
echo -e "${GREEN}╚════════════════════════════════════╝${RESET}"
echo ""

# ── 사전 조건 확인 ─────────────────────

if ! command -v claude &> /dev/null; then
  echo -e "${RED}❌ Claude Code가 설치되어 있지 않습니다.${RESET}"
  echo ""
  echo "  설치 방법:"
  echo "  npm install -g @anthropic-ai/claude-code"
  echo "  claude login"
  exit 1
fi

if ! command -v python3 &> /dev/null; then
  echo -e "${YELLOW}⚠️  python3 미설치 — 이모지 카운트를 건너뜁니다.${RESET}"
fi

# CLAUDE.md가 현재 디렉토리에 있는지 확인
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ! -f "$SCRIPT_DIR/CLAUDE.md" ]]; then
  echo -e "${RED}❌ CLAUDE.md를 찾을 수 없습니다.${RESET}"
  echo "  blog-writer.sh와 같은 폴더에서 실행하세요."
  exit 1
fi

# 스크립트 실행 위치를 프로젝트 루트로 변경 (CLAUDE.md 인식용)
cd "$SCRIPT_DIR"

# ── 입력 받기 ──────────────────────────

print_line
echo -e "  ${BOLD}리뷰 정보 입력${RESET}"
print_line
echo ""

echo -e "  리뷰 종류를 선택하세요:"
echo "    1) 🍜  맛집 (음식점)"
echo "    2) ☕  카페"
echo "    3) 📦  제품 리뷰"
echo "    4) 🏞️  장소 / 여행지"
echo ""
ask "번호 입력 (1-4): " TYPE_NUM

case "$TYPE_NUM" in
  1) TYPE="맛집 (음식점)"; PHOTO_MIN=10 ;;
  2) TYPE="카페";           PHOTO_MIN=10 ;;
  3) TYPE="제품 리뷰";      PHOTO_MIN=7  ;;
  4) TYPE="장소 / 여행지";  PHOTO_MIN=7  ;;
  *) TYPE="맛집 (음식점)";  PHOTO_MIN=10 ;;
esac

echo ""
ask "업체 / 제품 이름: " NAME
ask "메인 키워드 (예: 수원시청역 카페): " KEYWORD
ask "위치 / 주소 (없으면 엔터): " LOCATION
ask "추가 정보 — 영업시간·가격 등 (없으면 엔터): " EXTRA

echo ""
echo -e "  ${YELLOW}개인 경험을 입력하세요.${RESET}"
echo -e "  ${CYAN}(입력 후 빈 줄 + 엔터로 완료 / 없으면 바로 엔터)${RESET}"
echo ""

EXPERIENCE=""
while IFS= read -r line < /dev/tty; do
  [[ -z "$line" ]] && break
  EXPERIENCE+="$line"$'\n'
done

echo ""
ask "결과를 파일로 저장할까요? (y/n): " SAVE_CHOICE

FILENAME=""
if [[ "$SAVE_CHOICE" =~ ^[Yy]$ ]]; then
  # 파일명 안전 처리: 공백→_, 특수문자 제거
  SAFE_NAME=$(echo "$NAME" | tr ' ' '_' | tr -cd '[:alnum:]_가-힣')
  DEFAULT_FILENAME="${SAFE_NAME}_블로그.txt"
  ask "파일명 (기본: ${DEFAULT_FILENAME}): " FILENAME
  FILENAME="${FILENAME:-$DEFAULT_FILENAME}"
fi

# ── 프롬프트 조립 ──────────────────────

PROMPT="다음 정보를 바탕으로 네이버 블로그 포스팅을 작성해주세요.

## 기본 정보
- 리뷰 종류: ${TYPE}
- 업체 / 제품 이름: ${NAME}
- 메인 키워드: ${KEYWORD}"

[[ -n "$LOCATION" ]] && PROMPT+="
- 위치: ${LOCATION}"

[[ -n "$EXTRA" ]] && PROMPT+="
- 추가 정보: ${EXTRA}"

if [[ -n "$EXPERIENCE" ]]; then
  PROMPT+="

## 작성자 개인 경험
${EXPERIENCE}
위 경험을 1인칭 시점으로 자연스럽게 녹여주세요."
else
  PROMPT+="

## 참고사항
개인 경험 정보 없음.
'${NAME}'에 대한 일반적인 특징과 장점을 바탕으로
마치 직접 방문/사용한 것처럼 자연스럽게 작성해주세요."
fi

# ── Claude 호출 ────────────────────────

echo ""
print_line
echo -e "  ${BOLD}⏳ 블로그 포스팅 생성 중...${RESET}"
print_line
echo ""

# 에러를 임시 파일에 저장해 실패 시 보여줌
ERR_FILE=$(mktemp)
trap 'rm -f "$ERR_FILE"' EXIT

FULL_RESULT=$(claude -p "$PROMPT" 2>"$ERR_FILE") || {
  echo -e "${RED}❌ Claude 실행 실패${RESET}"
  echo ""
  cat "$ERR_FILE"
  echo ""
  echo "  확인사항:"
  echo "  1. claude login 완료 여부"
  echo "  2. 네트워크 연결 상태"
  exit 1
}

if [[ -z "$FULL_RESULT" ]]; then
  echo -e "${RED}❌ 빈 응답을 받았습니다.${RESET}"
  exit 1
fi

# ── 블로그 본문과 체크 결과 분리 ────────

# ---CHECK--- 구분선 기준으로 분리
if echo "$FULL_RESULT" | grep -q "^---CHECK---"; then
  BLOG_BODY=$(echo "$FULL_RESULT" | sed '/^---CHECK---/,$d')
  CHECK_BLOCK=$(echo "$FULL_RESULT" | sed -n '/^---CHECK---/,$ p')
else
  # 구분선 없으면 전체를 본문으로 취급
  BLOG_BODY="$FULL_RESULT"
  CHECK_BLOCK=""
fi

# ── 결과 출력 ──────────────────────────

echo "$BLOG_BODY"

# ── 품질 분석 ──────────────────────────

echo ""
print_line
echo -e "  ${BOLD}📊 품질 분석${RESET}"
print_line

# 글자수
CHARS=$(count_chars "$BLOG_BODY")
if [[ "$CHARS" -ge 1500 ]] 2>/dev/null; then
  echo -e "  글자수:      ${GREEN}${BOLD}${CHARS}자 ✅${RESET}"
else
  echo -e "  글자수:      ${YELLOW}${BOLD}${CHARS}자 ⚠️  (1,500자 이상 권장)${RESET}"
fi

# 이모지
EMOJIS=$(count_emoji "$BLOG_BODY")
if [[ "$EMOJIS" == "4" ]]; then
  echo -e "  이모지:      ${GREEN}${BOLD}${EMOJIS}개 ✅${RESET}"
else
  echo -e "  이모지:      ${YELLOW}${BOLD}${EMOJIS}개 ⚠️  (정확히 4개 필요)${RESET}"
fi

# 키워드 반복
KW=$(count_keyword "$BLOG_BODY" "$KEYWORD")
if [[ "$KW" -ge 6 ]] 2>/dev/null; then
  echo -e "  키워드 반복: ${GREEN}${BOLD}${KW}회 ✅${RESET}"
else
  echo -e "  키워드 반복: ${YELLOW}${BOLD}${KW}회 ⚠️  (6회 이상 권장)${RESET}"
fi

# 사진 마커
PHOTOS=$(count_photos "$BLOG_BODY")
if [[ "$PHOTOS" -ge "$PHOTO_MIN" ]] 2>/dev/null; then
  echo -e "  사진 마커:   ${GREEN}${BOLD}${PHOTOS}개 ✅${RESET}"
else
  echo -e "  사진 마커:   ${YELLOW}${BOLD}${PHOTOS}개 ⚠️  (${PHOTO_MIN}개 이상 필요)${RESET}"
fi

print_line

# ── 파일 저장 ──────────────────────────

if [[ -n "$FILENAME" ]]; then
  echo "$BLOG_BODY" > "$FILENAME"
  echo ""
  echo -e "  ${GREEN}💾 저장 완료:${RESET} ${FILENAME}"
fi

echo ""
echo -e "  ${CYAN}Tip: 네이버 블로그 에디터에 붙여넣기 후 전체 선택 → 중앙정렬 적용${RESET}"
echo ""
