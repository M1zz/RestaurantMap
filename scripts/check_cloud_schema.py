#!/usr/bin/env python3
"""SwiftData 모델의 저장 칸이 CloudKit 운영 스키마에 다 배포됐는지 본다.

스토어 빌드는 운영 환경에 새 칸을 만들 수 없다. 운영에 없는 칸에 값을 쓴 기기는 iCloud 올리기가
조용히 통째로 멈춘다(2026.51 '한 대만 백업이 안 돼요'). 그래서 배포한 칸을
docs/engineering/cloudkit-production-schema.txt 에 적어 두고, 거기 없는 칸이 생기면 배포를 막는다.

새 칸을 더했으면:
  1. 디버그 빌드를 -cloudKitSchemaWarmup 인자로 띄운다(표본에 새 칸 값을 넣어 둘 것 → RestaurantMapApp.swift)
  2. CloudKit 콘솔 ▸ iCloud.com.Ysoup.restaurantmap ▸ Deploy Schema Changes 로 운영에 올린다
  3. 그 칸을 목록 파일에 더한다
"""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
listed = {line.strip() for line in (root / "docs/engineering/cloudkit-production-schema.txt").read_text().splitlines()
          if line.strip() and not line.startswith("#")}

found = set()
for path in (root / "RestaurantMap").rglob("*.swift"):
    text = path.read_text()
    for m in re.finditer(r"^@Model\s*\n(?:final\s+)?class\s+(\w+)[^\n]*\{\n(.*?)^\}", text, re.S | re.M):
        model, body = m.group(1), m.group(2)
        transient = False
        for line in body.splitlines():
            if re.match(r"^    @Transient", line):
                transient = True
            v = re.match(r"^    (?:@\w+(?:\([^)]*\))?\s+)*var\s+(\w+)\s*:[^{]*?(=.*)?$", line)
            if v and not line.rstrip().endswith("{"):
                if not transient and "@Transient" not in line:
                    found.add(f"{model}.{v.group(1)}")
                transient = False
            elif line.strip() and not line.strip().startswith(("//", "///", "@")):
                transient = False

missing = sorted(found - listed)
if missing:
    print("❌ CloudKit 운영 스키마에 아직 없는 칸 — 운영에 배포한 뒤 목록 파일에 더할 것:")
    for name in missing:
        print("   ", name)
    print("   (방법은 scripts/check_cloud_schema.py 맨 위)")
    sys.exit(1)
print(f"✅ CloudKit 운영 스키마: 모델 칸 {len(found)}개 모두 배포됨")
