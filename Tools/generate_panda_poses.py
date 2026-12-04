#!/usr/bin/env python3
"""批量生成熊猫各姿态设计稿（硅基流动 Qwen-Image）。key 只从环境变量读取。"""
import os
import subprocess
import sys

PROMPTS = {
    "play": "扁平化矢量卡通风格的大熊猫，全身完整，圆滚滚的大白肚子，有两只手和两只脚，屁股蹲坐在地，两只手抱着一根绿色的竹笋举在身前玩耍，大大的黑眼圈，亮亮的眼睛，粉色脚垫，简洁扁平色块加深色描边，纯白背景，无阴影，单个角色，居中，儿童绘本插画，画面干净无任何文字",
    "eat": "扁平化矢量卡通风格的大熊猫，全身完整，圆滚滚的大白肚子，有两只手和两只脚，屁股蹲坐在地，两只手捧着一根绿色竹笋正在啃食，嘴巴张开，大大的黑眼圈，亮亮的眼睛，粉色脚垫，简洁扁平色块加深色描边，纯白背景，无阴影，单个角色，居中，儿童绘本插画，画面干净无任何文字",
    "walk": "扁平化矢量卡通风格的大熊猫，全身完整，侧面视角，正在用两条后腿慢悠悠地走路，两条腿一前一后，两只手自然摆动，圆滚滚的大白肚子，大大的黑眼圈，亮亮的眼睛，粉色脚垫，简洁扁平色块加深色描边，纯白背景，无阴影，单个角色，居中，儿童绘本插画，画面干净无任何文字",
    "crawl": "扁平化矢量卡通风格的大熊猫，全身完整，侧面视角，四脚着地快速爬行，四条腿分开正在迈步，圆滚滚的大白肚子，大大的黑眼圈，亮亮的眼睛，粉色脚垫，简洁扁平色块加深色描边，纯白背景，无阴影，单个角色，居中，儿童绘本插画，画面干净无任何文字",
    "roll": "扁平化矢量卡通风格的大熊猫，全身蜷成一团圆球，抱团打滚，四肢收进身体里，只能看到圆圆的身体和露出的脸，大大的黑眼圈，亮亮的眼睛，简洁扁平色块加深色描边，纯白背景，无阴影，单个角色，居中，儿童绘本插画，画面干净无任何文字",
    "sleep": "扁平化矢量卡通风格的大熊猫，侧躺睡觉，蜷成一团，闭着眼睛，圆滚滚的大白肚子，黑色四肢，简洁扁平色块加深色描边，纯白背景，无阴影，单个角色，居中，儿童绘本插画，画面干净无任何文字",
}

NEGATIVE = "水印，文字，英文字母，签名，logo，阴影，地面阴影，背景，多个角色，裁切，多余肢体，模糊，写实，3D"


def run(name, prompt, seed):
    cmd = [
        sys.executable, "Tools/generate_sprite.py",
        "--name", f"panda_pose_{name}", "--count", "1",
        "--seed", str(seed), "--no-watermark", "--size", "1024x1024",
        "--negative", NEGATIVE, "--prompt", prompt,
    ]
    result = subprocess.run(cmd, capture_output=True, text=True)
    tail = (result.stdout + result.stderr).strip().splitlines()[-1:] or [""]
    print(f"[{name}] {tail[0]}")
    return result.returncode == 0


if __name__ == "__main__":
    seeds = {"play": 811, "eat": 821, "walk": 831, "crawl": 841, "roll": 851, "sleep": 861}
    ok = True
    for name, prompt in PROMPTS.items():
        ok = run(name, prompt, seeds[name]) and ok
    print("done" if ok else "some failed")
