"""Generate gallery-only compressed textures from the existing pinned Rugby HQ artwork."""
from pathlib import Path
from urllib.request import urlopen
from io import BytesIO
from PIL import Image, ImageOps

SOURCE = "https://raw.githubusercontent.com/rdhforeclosureconqueror-sys/Mufasa.fitness.node/e1c32f4b223bfee9b4fe7fffdd6c46991337f049/public/assets/rugby/backgrounds/"
NAMES = ["157E7194-1612-46DD-AFED-06C9396FD18B.png","31C75BC0-07AF-47F5-95E1-7EB70E4EAB5E.png","3C713031-6070-4860-AD08-209895D1FD15.png","66F547FD-93D8-45F5-B3CD-B17DAB57563C.png","7D6D2BB2-8267-4EF5-9298-DA07CE7B18DD.png","9C28BFE6-A022-46DC-ADEB-9DD37816412B.png","AC1917EE-D628-44D2-9024-723DED961C0F.png","BD999851-BB19-498C-A843-2FDDB2692EB3.png","F8B5B19D-FF9B-43C4-A778-AD3784A6441F.png"]
out = Path("assets/rdh_gallery")
out.mkdir(parents=True, exist_ok=True)
atlas = Image.new("RGB", (1536, 1152))
for i, name in enumerate(NAMES):
    with urlopen(SOURCE + name, timeout=60) as response:
        data = response.read(5_000_001)
    assert len(data) <= 5_000_000
    with Image.open(BytesIO(data)) as original:
        original = original.convert("RGB")
        tile = ImageOps.fit(original, (512, 384), Image.Resampling.LANCZOS)
        atlas.paste(tile, ((i % 3) * 512, (i // 3) * 384))
        if i == 0:
            ImageOps.fit(original, (1024, 576), Image.Resampling.LANCZOS).save(out / "ceiling.jpg", quality=85, optimize=True)
            loading = ImageOps.contain(original, (1024, 1024), Image.Resampling.LANCZOS)
            assert abs(loading.width * original.height - loading.height * original.width) <= max(original.size)
            loading.save(out / "loading.png", optimize=True)
atlas.save(out / "atlas.jpg", quality=85, optimize=True)
size = sum(p.stat().st_size for p in out.glob("*.jpg"))
assert 0 < size < 2_000_000, size
print(f"RDH gallery compressed assets: {size} bytes")

for name in ("waterfallsoundbowl", "yoga", "poolside", "runclub", "fitness"):
    with urlopen("https://raw.githubusercontent.com/rdhforeclosureconqueror-sys/Mufasa.fitness.node/d6b74f0f7d10c294ab5341525889b0eb74bf5e31/public/" + name + ".jpg", timeout=60) as response:
        data = response.read(5_000_001)
    assert len(data) <= 5_000_000
    with Image.open(BytesIO(data)) as original:
        ImageOps.fit(original.convert("RGB"), (768, 432), Image.Resampling.LANCZOS).save(out / ("community_" + name + ".jpg"), quality=85, optimize=True)
