#echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
#source ~/.zshrc

#!/usr/bin/env bash
set -euo pipefail

# Colors & styling
BOLD='\033[1m'
DIM='\033[2m'
CYAN='\033[36m'
GREEN='\033[32m'
YELLOW='\033[33m'
RED='\033[31m'
MAGENTA='\033[35m'
RESET='\033[0m'

if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
    echo -e "${RED}✖ ffmpeg/ffprobe not installed.${RESET} Run: ${BOLD}sudo pacman -S ffmpeg${RESET}" >&2
    exit 1
fi

if [[ $# -lt 1 ]]; then
    echo -e "Usage: ${BOLD}$(basename "$0")${RESET} <file_or_directory>" >&2
    exit 1
fi

TARGET="$1"
OUTDIR="${XDG_DOWNLOAD_DIR:-$HOME/Downloads}"
mkdir -p "$OUTDIR"

human_size() {
    local bytes="$1"
    awk -v b="$bytes" 'BEGIN {
        split("B KB MB GB TB", u);
        s=1;
        while (b >= 1024 && s < 5) { b/=1024; s++ }
        printf "%.2f %s", b, u[s]
    }'
}

format_time() {
    local sec="${1%.*}"
    sec="${sec:-0}"
    printf "%02d:%02d:%02d" $((sec/3600)) $(((sec%3600)/60)) $((sec%60))
}

draw_bar() {
    local pct="$1" speed="$2" fps="$3" eta="$4"
    local width=32
    local filled=$(( pct * width / 100 ))
    local empty=$(( width - filled ))
    local bar=""
    for ((i=0; i<filled; i++)); do bar+="█"; done
    for ((i=0; i<empty; i++)); do bar+="░"; done
    printf "\r  ${CYAN}[%s]${RESET} ${BOLD}%3d%%${RESET}  ${DIM}│${RESET}  %s fps  ${DIM}│${RESET}  %s  ${DIM}│${RESET}  ETA %s   " \
        "$bar" "$pct" "$fps" "$speed" "$eta"
}

# Collect files
files=()
if [[ -f "$TARGET" ]]; then
    files=("$TARGET")
elif [[ -d "$TARGET" ]]; then
    shopt -s nullglob nocaseglob
    files=("$TARGET"/*.{mp4,mkv,mov,avi,webm,flv,m4v,ts})
    shopt -u nullglob nocaseglob
else
    echo -e "${RED}✖ Invalid path:${RESET} $TARGET" >&2
    exit 1
fi

if [[ ${#files[@]} -eq 0 ]]; then
    echo -e "${YELLOW}⚠ No supported video files found in:${RESET} $TARGET"
    exit 0
fi

total_files=${#files[@]}
converted_count=0
skipped_count=0
total_in_bytes=0
total_out_bytes=0

echo -e "\n${BOLD}${CYAN}╭──────────────────────────────────────────────────────────╮${RESET}"
echo -e "${BOLD}${CYAN}│${RESET}  ${BOLD}NVENC 720p30 Video Downscaler${RESET}  ${DIM}(RTX 3070 Ti • CUDA)${RESET}     ${BOLD}${CYAN}│${RESET}"
echo -e "${BOLD}${CYAN}╰──────────────────────────────────────────────────────────╯${RESET}"
echo -e "  ${DIM}Output Dir :${RESET} $OUTDIR"
echo -e "  ${DIM}Queue Size :${RESET} $total_files file(s)\n"

process_file() {
    local idx="$1" infile="$2"
    local base outfile in_bytes out_bytes dur res orig_fps pct speed fps eta

    base="$(basename "$infile")"
    base_noext="${base%.*}"
    outfile="${OUTDIR}/${base_noext}_720p30.mp4"

    echo -e "${BOLD}[${idx}/${total_files}]${RESET} ${MAGENTA}${base}${RESET}"

    if [[ "$infile" == *_720p30.mp4 ]] || [[ -e "$outfile" ]]; then
        echo -e "  ${YELLOW}↷ Skipped${RESET} ${DIM}(already exists or already converted)${RESET}\n"
        ((skipped_count++)) || true
        return 0
    fi

    # Probe source metadata
    in_bytes=$(stat -c%s "$infile" 2>/dev/null || echo 0)
    dur=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$infile" 2>/dev/null || echo 0)
    dur="${dur%.*}"
    dur="${dur:-0}"
    res=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$infile" 2>/dev/null || echo "?x?")
    orig_fps=$(ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of default=noprint_wrappers=1:nokey=1 "$infile" 2>/dev/null | awk -F/ '{if($2>0) printf "%.0f", $1/$2; else print "?"}')

    echo -e "  ${DIM}Source :${RESET} ${res} @ ${orig_fps}fps  ${DIM}│${RESET}  Duration: $(format_time "$dur")  ${DIM}│${RESET}  Size: $(human_size "$in_bytes")"

    # Hide cursor while drawing progress bar
    tput civis 2>/dev/null || true
    trap 'tput cnorm 2>/dev/null || true' EXIT

    speed="0.0x"
    fps="0"
    pct=0
    eta="--:--"

    while IFS='=' read -r key val; do
        case "$key" in
            fps)
                fps=$(printf "%.0f" "$val" 2>/dev/null || echo "0")
                ;;
            speed)
                speed="${val// /}"
                ;;
            out_time_us)
                if [[ "$dur" -gt 0 ]] && [[ "$val" =~ ^[0-9]+$ ]]; then
                    cur_sec=$(( val / 1000000 ))
                    pct=$(( cur_sec * 100 / dur ))
                    [[ $pct -gt 99 ]] && pct=99

                    num_speed="${speed%x}"
                    if awk "BEGIN {exit !($num_speed > 0)}" 2>/dev/null; then
                        rem=$(( dur - cur_sec ))
                        [[ $rem -lt 0 ]] && rem=0
                        eta_sec=$(awk -v r="$rem" -v s="$num_speed" 'BEGIN {printf "%.0f", r / s}')
                        eta=$(printf "%02d:%02d" $((eta_sec/60)) $((eta_sec%60)))
                    fi
                fi
                ;;
            progress)
                if [[ "$val" == "end" ]]; then
                    draw_bar 100 "$speed" "$fps" "00:00"
                else
                    draw_bar "$pct" "$speed" "$fps" "$eta"
                fi
                ;;
        esac
    done < <(
        ffmpeg -nostdin -hide_banner -loglevel error \
            -hwaccel cuda \
            -i "$infile" \
            -vf "scale='if(gt(iw,ih),-2,min(720,iw))':'if(gt(iw,ih),min(720,ih),-2)',fps=fps=30:round=near" \
            -c:v h264_nvenc -cq 24 -preset p5 -rc vbr -b:v 0 -pix_fmt yuv420p \
            -c:a aac -b:a 128k \
            -movflags +faststart \
            -progress pipe:1 \
            "$outfile"
    )

    tput cnorm 2>/dev/null || true
    echo ""

    out_bytes=$(stat -c%s "$outfile" 2>/dev/null || echo 0)
    saved_pct=0
    if [[ "$in_bytes" -gt 0 ]]; then
        saved_pct=$(( (in_bytes - out_bytes) * 100 / in_bytes ))
    fi

    echo -e "  ${GREEN}✔ Done   :${RESET} $(human_size "$out_bytes") ${DIM}(${saved_pct}% smaller)${RESET} → ${DIM}${outfile}${RESET}\n"

    ((converted_count++)) || true
    total_in_bytes=$(( total_in_bytes + in_bytes ))
    total_out_bytes=$(( total_out_bytes + out_bytes ))
}

idx=1
for file in "${files[@]}"; do
    process_file "$idx" "$file"
    ((idx++)) || true
done

echo -e "${BOLD}${CYAN}────────────────────────────────────────────────────────────${RESET}"
echo -e "  ${BOLD}Summary:${RESET} ${GREEN}${converted_count} converted${RESET}, ${YELLOW}${skipped_count} skipped${RESET}"
if [[ "$converted_count" -gt 0 ]]; then
    echo -e "  ${BOLD}Storage:${RESET} $(human_size "$total_in_bytes") → $(human_size "$total_out_bytes")"
fi
echo ""
