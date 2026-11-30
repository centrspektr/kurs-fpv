#!/usr/bin/env python3
"""Сборка "просто игра": складывает в apk/www все файлы Лётной школы для приложения на телефон.

Запуск из корня репозитория:  python3 apk/sborka.py
Основные файлы курса не меняет: берёт их как есть и в КОПИИ:
- первая страница приложения index.html сразу открывает shkola.html (имя не меняем: комнаты и тренажёры
  смотрят на имя страницы и выбирают по нему свои файлы, в приложении должно быть как на сайте);
- config.js заменяется на apk/config-igra.js (igra: true, сервера нет);
- рядом с каждой страницей кладётся igra.js и подключается первым скриптом;
- в каждую страницу ставится запрет на чужие адреса (Content-Security-Policy: только свои файлы);
- со страницы школы убираются perenos.js (переезд сайта) и rejting.js (рейтинг на сервере);
- не копируются: город и обычные страницы, откаты, офлайн-копия сайта, служебные папки.
В конце проверяет подключения в страницах: нет чужих адресов, путей от корня, выхода из папки приложения, все файлы на месте.
"""
import os, re, shutil, sys, json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'apk', 'www')
SKIP_DIRS = {'.git', '.github', '.gitverse', 'apk', 'otkat', 'node_modules'}
SKIP_FILES = {'index.html', 'new.html', 'prosto.html', 'prosto-new.html', 'sw.js', 'sw-kurs.js', 'pwa.js', 'fayly.json',
              'manifest.webmanifest', 'manifest-new.webmanifest', 'perenos.js', 'rejting.js', 'trener-panel.js',
              'kosmos-kurs-proba.js', 'KARTA.md', 'README.md', '.gitignore', '.nojekyll'}
CSP = ("<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'self' 'unsafe-inline' data: blob:; "
       "connect-src 'self' data: blob:; img-src 'self' data: blob:; media-src 'self' data: blob:; "
       "script-src 'self' 'unsafe-inline' blob:; worker-src 'self' blob:; frame-src 'self'; form-action 'none'; base-uri 'self'\">")


def page(path, first):
    s = open(path, encoding='utf-8').read()
    if first:
        s = re.sub(r'<script src="(perenos|rejting)\.js[^"]*"></script>', '', s)
        s = re.sub(r"window\.PLAIN_URL = '[^']*';", "window.PLAIN_URL = '';", s)
        s = re.sub(r'<title>[^<]*</title>', '<title>Лётная школа FPV</title>', s)
        for bad in ('perenos.js', 'rejting.js'):
            if bad in s:
                sys.exit('в странице школы остался ' + bad)
    add = CSP + '<script src="igra.js"></script>'
    s2, n = re.subn(r'(<meta charset=[^>]*>)', lambda m: m.group(1) + add, s, count=1, flags=re.I)
    if not n:
        s2, n = re.subn(r'(<head[^>]*>)', lambda m: m.group(1) + add, s, count=1, flags=re.I)
    if not n:
        sys.exit('не нашёл <head> в ' + path)
    open(path, 'w', encoding='utf-8').write(s2)
    # проверка путей в подключениях
    for m in re.finditer(r'(?:src|href)\s*=\s*["\']([^"\']+)["\']', s2):
        u = m.group(1)
        if '.' not in u:   # кусок адреса, который страница дособирает сама (golos + -new.js)
            continue
        if u.startswith(('data:', 'blob:', '#', 'javascript:')) or '${' in u or "'+" in u or u.startswith("'"):
            continue
        if u.startswith('/') or re.match(r'^[a-z]+:', u, re.I):
            WARN.append('%s: чужой адрес или путь от корня: %s' % (os.path.relpath(path, OUT), u[:90]))
            continue
        # "../" внутри своих же папок приложения допустим (тренажёры берут общие файлы из trenazhery/), наружу - нет
        t = os.path.normpath(os.path.join(os.path.dirname(path), u.split('?')[0].split('#')[0]))
        if not (t + os.sep).startswith(OUT + os.sep):
            WARN.append('%s: путь выходит из приложения: %s' % (os.path.relpath(path, OUT), u[:90]))
        elif not os.path.exists(t):
            WARN.append('%s: нет файла: %s' % (os.path.relpath(path, OUT), u[:90]))


WARN = []
START = '''<!DOCTYPE html>
<html lang="ru"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">
<title>Лётная школа FPV</title><style>html,body{margin:0;height:100%;background:#0a0c18}</style>
<script>location.replace('shkola.html');</script></head><body></body></html>
'''


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    n = size = 0
    pages = []
    for d, dirs, files in os.walk(ROOT):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
        rel = os.path.relpath(d, ROOT)
        for f in files:
            if rel == '.' and f in SKIP_FILES:
                continue
            if f.endswith(('.md', '.py', '.yml')) or f.startswith('.'):
                continue
            src = os.path.join(d, f)
            name = f
            dst = os.path.join(OUT, rel, name)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(src, dst)
            n += 1
            size += os.path.getsize(dst)
            if name.endswith('.html'):
                pages.append((dst, rel == '.' and f == 'shkola.html'))
    shutil.copyfile(os.path.join(ROOT, 'apk', 'config-igra.js'), os.path.join(OUT, 'config.js'))
    if not os.path.isfile(os.path.join(OUT, 'shkola.html')):
        sys.exit('нет shkola.html')
    open(os.path.join(OUT, 'index.html'), 'w', encoding='utf-8').write(START)
    for dst, first in pages:
        shutil.copyfile(os.path.join(ROOT, 'apk', 'igra.js'), os.path.join(os.path.dirname(dst), 'igra.js'))
        page(dst, first)
    print('Готово: %d файлов, %.1f МБ, страниц %d -> %s' % (n, size / 1e6, len(pages), os.path.relpath(OUT, ROOT)))
    if WARN:
        print('ВНИМАНИЕ, пути не по правилу (%d):' % len(WARN))
        for w in WARN:
            print('  ' + w)
        if '--strogo' in sys.argv:
            sys.exit(1)


if __name__ == '__main__':
    main()
