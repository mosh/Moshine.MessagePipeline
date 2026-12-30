"""Preview BaGetter updates for the sibling Samples checkout. Pass --apply to write."""
import argparse
import json
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path, PureWindowsPath

ROOT = Path(__file__).resolve().parents[2] / 'Moshine.MessagePipeline.Samples'
FEED = 'http://10.88.111.7:5555/v3/index.json'
REF = re.compile(r'(<NuGetReference\b[^>]*?\bInclude=")([^":]+):([*]|\[[0-9.]+\])"')
PROJECT = re.compile(r'<ProjectReference\s+Include="([^"]+)"\s*(?:/>|>.*?</ProjectReference>)', re.S)
STABLE = re.compile(r'\d+(?:\.\d+){1,3}')


def read_json(url):
    with urllib.request.urlopen(url, timeout=10) as response:
        return json.load(response)


def version(value):
    numbers = tuple(map(int, value.split('.')))
    return numbers + (0,) * (4 - len(numbers))


def convert_projects(path, text, latest, missing):
    root = ET.fromstring(text)
    refs = root.findall('.//{*}ProjectReference')
    if [node.get('Include') for node in refs] != PROJECT.findall(text):
        sys.exit(f'Check unsupported project references in {path}')
    existing = {node.get('Include').split(':')[0].lower()
                for node in root.findall('.//{*}NuGetReference')}

    def convert(match):
        name = PureWindowsPath(match[1]).stem
        key = name.lower()
        if key not in latest:
            missing.add(name)
            return match[0]
        if key in existing:
            sys.exit(f'Check duplicate reference to {name} in {path}')
        existing.add(key)
        include = f'{name}:[{latest[key]}]'
        print(f'{path.stem}: {match[1]} -> {include}')
        private = re.search(r'\s*<Private>[^<]*</Private>\s*', match[0])
        if private:
            return f'<NuGetReference Include="{include}">{private[0]}</NuGetReference>'
        return f'<NuGetReference Include="{include}" />'

    return PROJECT.sub(convert, text)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--convert-projects', action='store_true',
                        help='Convert matching ProjectReference entries only')
    args = parser.parse_args()
    files = {p: p.read_bytes().decode() for p in sorted(ROOT.rglob('*.elements'))}
    if not files:
        sys.exit(f'No projects under {ROOT}')
    for path, text in files.items():
        refs = ET.fromstring(text).findall('.//{*}NuGetReference')
        matches = list(REF.finditer(text))
        if [n.get('Include') for n in refs] != [m[2]+':'+m[3] for m in matches]:
            sys.exit(f'Check unsupported references in {path}')

    index = read_json(FEED)
    search = next(r['@id'] for r in index['resources']
                  if r['@type'].startswith('SearchQueryService'))
    latest = {}
    skip = 0
    while True:
        page = read_json(f'{search}?q=&prerelease=false&skip={skip}&take=100')
        for package in page['data']:
            name = package['id'].lower()
            current = package['version']
            if STABLE.fullmatch(current):
                latest[name] = current
        skip += len(page['data'])
        if skip >= page['totalHits']:
            break
        if not page['data']:
            sys.exit('Incomplete BaGetter search results')

    missing = set()
    changes = {}
    for path, text in files.items():
        def replace(match):
            prefix, name, old = match.groups()
            new = latest.get(name.lower())
            if not new or (old != '*' and version(old[1:-1]) >= version(new)):
                return match[0]
            print(f'{path.stem}: {name} {old} -> [{new}]')
            return f'{prefix}{name}:[{new}]"'
        if args.convert_projects:
            updated = convert_projects(path, text, latest, missing)
        else:
            updated = REF.sub(replace, text)
        if updated != text:
            ET.fromstring(updated)
            changes[path] = updated
    if missing:
        print('Kept project references without stable BaGetter packages:', ', '.join(sorted(missing)))
    if args.apply:
        for path in changes:
            if path.read_bytes().decode() != files[path]:
                sys.exit(f'File changed during lookup: {path}')
            with path.open('r+b'):
                pass
        for path, updated in changes.items():
            path.write_bytes(updated.encode())
    print(f'{len(files)} projects checked, {len(changes)} ' +
          ('updated' if args.apply else 'would change'))

if __name__ == '__main__':
    try:
        main()
    except OSError as error:
        sys.exit(str(error))
