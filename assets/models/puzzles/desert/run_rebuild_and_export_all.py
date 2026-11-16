import subprocess
import sys
import os

BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
BASE_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert"

scripts = [
    # 1. Step blocks (1-cell, 2-cell)
    "build_step_blocks.py",
    "export_step_blocks.py",
    # 2. Socket plates (1-cell, 2-cell)
    "build_socket_plates.py",
    "export_socket_plates.py",
    # 3. Reset pedestal
    "build_reset_pedestal.py",
    "export_reset_pedestal.py",
    # 4. Blowable sand pile
    "build_blowable_sand_pile.py",
    "export_blowable_sand_pile.py",
]

for s in scripts:
    s_path = os.path.join(BASE_DIR, s)
    print(f"\n>>> RUNNING: {s} ...")
    cmd = [BLENDER, "--background", "--python", s_path]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        print(f"[ERROR in {s}]:\n{res.stderr}\n{res.stdout}")
        sys.exit(1)
    else:
        # In các dòng quan trọng
        for line in res.stdout.splitlines():
            if "[OK]" in line or "[EXPORT" in line or "COMPLETE" in line or "Saved" in line:
                print("  ", line)

print("\n=== TẤT CẢ 5 MÔ HÌNH BLENDER ĐÃ ĐƯỢC TÁI XÂY DỰNG & XUẤT GLB THÀNH CÔNG ===")
