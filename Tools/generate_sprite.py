#!/usr/bin/env python3
"""用硅基流动生图接口生成像素素材设计稿。

用法：
  python3 Tools/generate_sprite.py \
    --name cloud_sheep \
    --prompt "像素风游戏精灵，侧面视角，可爱的云朵羊……" \
    --count 2

key 读取顺序：
  1. 环境变量 SILICONFLOW_API_KEY
  2. ~/.zcode/v2/provider_config.json 中 providerId = new-provider-3 的 apiKey

生成的图片保存到 assets/generated/，只作为设计参考；最终游戏素材仍需缩到
14×14 / 20×20 并手工清理像素。脚本不会打印 key。
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request

DEFAULT_BASE = "https://api.siliconflow.com/v1"
DEFAULT_MODEL = "Qwen/Qwen-Image"
DEFAULT_NEGATIVE = (
    "模糊，抗锯齿，渐变，写实，3D，文字，水印，背景风景，多个角色，"
    "裁切，多余肢体，地面阴影，复杂细节"
)
DEFAULT_SIZE = "1328x1328"


def load_provider():
    """从 ZCode 的 provider_config.json 读取硅基流动的服务商配置。"""
    path = os.path.expanduser("~/.zcode/v2/provider_config.json")
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    rules = (
        data.get("config", {})
        .get("providerConfigRules", {})
        .get("providerRules", [])
    )
    for rule in rules:
        if rule.get("providerId") == "new-provider-3" or rule.get("providerName") == "硅基流动":
            conf = rule.get("config", {})
            return {
                "api_key": conf.get("access", {}).get("apiKey", ""),
                "base_url": conf.get("api", {}).get("baseUrl") or DEFAULT_BASE,
            }
    return None


def resolve_credentials():
    key = os.environ.get("SILICONFLOW_API_KEY", "").strip()
    base = os.environ.get("SILICONFLOW_BASE_URL", "").strip() or DEFAULT_BASE
    if key:
        return key, base
    provider = load_provider()
    if provider and provider["api_key"]:
        return provider["api_key"], provider["base_url"]
    print(
        "找不到硅基流动 key。请在 ZCode 里确认已添加「硅基流动」服务商，"
        "或设置环境变量 SILICONFLOW_API_KEY。",
        file=sys.stderr,
    )
    sys.exit(1)


def generate(api_key, base_url, model, prompt, negative, size, seed, steps, no_watermark):
    body = {
        "model": model,
        "prompt": prompt,
        "negative_prompt": negative,
        "image_size": size,
        "seed": seed,
        "num_inference_steps": steps,
    }
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }
    if no_watermark:
        headers["X-Enable-Watermark"] = "0"

    req = urllib.request.Request(
        base_url.rstrip("/") + "/images/generations",
        data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
        headers=headers,
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace")[:800]
        print(f"生图失败 HTTP {error.code}: {detail}", file=sys.stderr)
        sys.exit(1)
    except Exception as error:  # noqa: BLE001
        print(f"生图失败：{error}", file=sys.stderr)
        sys.exit(1)


def download(url, path):
    req = urllib.request.Request(url, headers={"User-Agent": "DesktopRanch/1.0"})
    with urllib.request.urlopen(req, timeout=120) as response:
        data = response.read()
    with open(path, "wb") as f:
        f.write(data)


def main():
    parser = argparse.ArgumentParser(description="Generate pixel-art design drafts via SiliconFlow.")
    parser.add_argument("--name", required=True, help="输出文件名前缀，如 cloud_sheep")
    parser.add_argument("--prompt", required=True, help="正向提示词")
    parser.add_argument("--negative", default=DEFAULT_NEGATIVE, help="负向提示词")
    parser.add_argument("--count", type=int, default=2, help="生成张数（不同 seed）")
    parser.add_argument("--model", default=DEFAULT_MODEL, help="模型 ID")
    parser.add_argument("--size", default=DEFAULT_SIZE, help="image_size，如 1328x1328")
    parser.add_argument("--steps", type=int, default=30, help="采样步数")
    parser.add_argument("--seed", type=int, default=42, help="起始 seed")
    parser.add_argument(
        "--no-watermark",
        action="store_true",
        help="关闭平台水印（仅下游处理场景使用；最终素材会重绘/缩放）",
    )
    parser.add_argument(
        "--out",
        default=os.path.join("assets", "generated"),
        help="输出目录",
    )
    args = parser.parse_args()

    api_key, base_url = resolve_credentials()
    os.makedirs(args.out, exist_ok=True)

    for index in range(args.count):
        seed = args.seed + index
        result = generate(
            api_key,
            base_url,
            args.model,
            args.prompt,
            args.negative,
            args.size,
            seed,
            args.steps,
            args.no_watermark,
        )
        images = result.get("images") or result.get("data") or []
        if not images:
            print(f"seed {seed} 没有返回图片：{json.dumps(result, ensure_ascii=False)[:500]}", file=sys.stderr)
            continue
        url = images[0].get("url") or images[0].get("b64_json")
        if not url or not url.startswith("http"):
            print(f"seed {seed} 返回格式不认识：{json.dumps(result, ensure_ascii=False)[:500]}", file=sys.stderr)
            continue
        path = os.path.join(args.out, f"{args.name}_{seed}.png")
        download(url, path)
        print(f"ok seed={seed} -> {path}")
        time.sleep(0.5)


if __name__ == "__main__":
    main()
