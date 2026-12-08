#!/usr/bin/env python3
import pathlib
import re
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parent.parent
image_line = re.compile(r'^\s*(?:-\s*)?image:\s*["\']?(ghcr\.io/cloudnative-pg/postgresql[^\s"\']*)["\']?\s*(?:#.*)?$')
image_ref = re.compile(r'^ghcr\.io/cloudnative-pg/postgresql(?::[\w][\w.\-]{0,127})?@sha256:[a-f0-9]{64}$')
images = set()
for area in (root / 'apps/casa', root / 'platform/casa'):
    for manifest in area.glob('*/manifests/**/*.yaml'):
        for line in manifest.read_text().splitlines():
            match = image_line.match(line)
            if match:
                image = match.group(1)
                if not image_ref.fullmatch(image):
                    sys.exit(f'{manifest.relative_to(root)}: image must have a sha256 digest: {image}')
                images.add(image)
if not images:
    sys.exit('No CloudNativePG PostgreSQL images found in manifest image fields')
for image in sorted(images):
    print(f'Verifying {image}', flush=True)
    subprocess.run([
        'cosign', 'verify',
        '--certificate-identity-regexp', '^https://github.com/cloudnative-pg/postgres-containers/',
        '--certificate-oidc-issuer', 'https://token.actions.githubusercontent.com',
        image,
    ], check=True, stdout=subprocess.DEVNULL)
