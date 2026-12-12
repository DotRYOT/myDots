#echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
#source ~/.zshrc

#!/usr/bin/env bash
set -euo pipefail

if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "ffmpeg is not installed. Run: sudo pacman -S ffmpeg" >&2
    exit 1
fi

if [[ $# -lt 1 ]]; then
    echo "Usage: $(basename "$0") <file_or_directory>" >&2
    exit 1
fi

TARGET="$1"
OUTDIR="${XDG_DOWNLOAD_DIR:-$HOME/Downloads}"
mkdir -p "$OUTDIR"

process_file() {
    local infile="$1"
    local base outfile

    if [[ "$infile" == *_720p30.mp4 ]]; then
        return 0
    fi

    base="$(basename "$infile")"
    base="${base%.*}"
    outfile="${OUTDIR}/${base}_720p30.mp4"

    if [[ -e "$outfile" ]]; then
        echo "Skipping (already exists): $outfile"
        return 0
    fi

    echo "Processing: $infile -> $outfile"

    ffmpeg -nostdin -hide_banner -loglevel warning -stats \
        -hwaccel cuda \
        -i "$infile" \
        -vf "scale='if(gt(iw,ih),-2,min(720,iw))':'if(gt(iw,ih),min(720,ih),-2)',fps=fps=30:round=near" \
        -c:v h264_nvenc -cq 24 -preset p5 -rc vbr -b:v 0 -pix_fmt yuv420p \
        -c:a aac -b:a 128k \
        -movflags +faststart \
        "$outfile"
}

if [[ -f "$TARGET" ]]; then
    process_file "$TARGET"
elif [[ -d "$TARGET" ]]; then
    shopt -s nullglob nocaseglob
    files=("$TARGET"/*.{mp4,mkv,mov,avi,webm,flv,m4v,ts})
    shopt -u nullglob nocaseglob

    if [[ ${#files[@]} -eq 0 ]]; then
        echo "No supported video files found in: $TARGET"
        exit 0
    fi

    for file in "${files[@]}"; do
        process_file "$file"
    done
else
    echo "Invalid path: $TARGET" >&2
    exit 1
fi
