# pip install cairosvg

#python -m venv ~/.venvs/svg2png
# ~/.venvs/svg2png/bin/pip install cairosvg
# ~/.venvs/svg2png/bin/python convert.py

# ~/.venvs/svg2png/bin/python ~/convert.py favicon.svg output.png "" 512

import sys
import cairosvg

svg_path = sys.argv[1]
png_path = sys.argv[2]
width = int(sys.argv[3]) if len(sys.argv) > 3 else None
height = int(sys.argv[4]) if len(sys.argv) > 4 else None

cairosvg.svg2png(
    url=svg_path,
    write_to=png_path,
    output_width=width,
    output_height=height,
)
print(f"Saved {png_path} (width={width}, height={height})")
