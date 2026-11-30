#!/usr/bin/env bash
# Проверка APK на эмуляторе телефона (запускает GitHub Actions). Интернет на эмуляторе выключен.
# Ставим, открываем игру, идём на этаж, включаем голос Леры, сворачиваем и возвращаем, заходим в комнату,
# жмём "назад", закрываем и открываем заново (прогресс на месте?). Результат - папка apk/proba: снимки и журнал.
# Шаги внутри игры передаются тестовой сборке командой (см. MainActivity.proba), в сборке для магазина этого входа нет.
set -u
P=ru.naumov.fpvshkola
OUT=apk/proba
mkdir -p "$OUT"
APK=$(ls apk/gotovo/*.apk | head -1)
snap() { adb exec-out screencap -p > "$OUT/$1.png"; echo "снимок $1"; }
js() { adb shell am start -n $P/.MainActivity --es proba "$(printf '%s' "$1" | base64 -w0)" > /dev/null; }

adb install -r "$APK" || { echo "НЕ УСТАНОВИЛОСЬ"; exit 1; }
adb shell settings put secure immersive_mode_confirmations confirmed || true
# интернет выключен: режим полёта + выключены Wi-Fi и мобильные данные
adb shell cmd connectivity airplane-mode enable || true
adb shell svc wifi disable || true
adb shell svc data disable || true
sleep 3
adb shell ping -c 1 -W 2 8.8.8.8 > "$OUT/set.txt" 2>&1 && echo "ВНИМАНИЕ: интернет не выключился" >> "$OUT/set.txt" || echo "интернета нет - так и надо" >> "$OUT/set.txt"
cat "$OUT/set.txt"

adb logcat -c
adb logcat -G 16M || true
adb shell am start -W -n $P/.MainActivity
sleep 20; snap 01-zapusk-20s
sleep 40; snap 02-holl-60s
adb shell wm size
adb shell input tap 1200 540; sleep 2

# счётчик звука и общий отчёт
js "window.__A=[];(function(){var P=HTMLMediaElement.prototype.play;HTMLMediaElement.prototype.play=function(){if(__A.indexOf(this)<0)__A.push(this);return P.apply(this,arguments);};})();
window.__R=function(t){try{console.log('PROBA '+t+' '+JSON.stringify({mode:window.SHKOLA&&SHKOLA.mode(),hidden:document.hidden,audio:__A.map(function(a){return (a.paused?'пауза':'играет')+'@'+a.currentTime.toFixed(1)+(a.ended?' конец':'')+' '+String(a.src).slice(0,12);}),naruzhu:window.KURS_IGRA_STOP,igra:window.KURS_IGRA,miss:(window.GOLOS&&GOLOS.miss?GOLOS.miss.length:null),w:innerWidth+'x'+innerHeight,dpr:devicePixelRatio,store:Object.keys(localStorage).join(','),ua:navigator.userAgent.replace(/.*(Chrome\/[0-9]+).*/,'\$1')}));}catch(e){console.log('PROBA '+t+' ошибка '+e);}};__R('holl');"
sleep 3

# этаж 1, урок у телевизора
js "SHKOLA.floor(0,'teor');setTimeout(function(){var b=document.getElementById('shTv');console.log('PROBA knopka uroka '+!!b);if(b)b.click();},3500);"
sleep 90; snap 03-etazh1-urok   # эмулятор рисует без видеокарты, комната урока строится около минуты
js "var b=[].slice.call(document.querySelectorAll('button')).filter(function(e){return e.offsetParent&&/Лера рассказывает/.test(e.textContent);})[0];console.log('PROBA knopka Lery '+!!b);if(b)b.click();setTimeout(function(){__R('golos-8s');},8000);"
sleep 14; snap 04-lera-govorit
# сворачиваем: каждую секунду пишем, играет ли звук
js "var n=0,iv=setInterval(function(){__R('svernuli-'+n);if(++n>14)clearInterval(iv);},1000);"
sleep 2
adb shell input keyevent KEYCODE_HOME; sleep 6; snap 05-svernuto
adb shell am start -W -n $P/.MainActivity; sleep 12; snap 06-vernulis

# этаж 3, комната практики (отдельная страница внутри игры)
js "SHKOLA.floor(2,'prak');setTimeout(function(){var b=document.getElementById('shRoom');console.log('PROBA knopka komnaty '+!!b);if(b)b.click();},3500);"
sleep 100; snap 07-etazh3-komnata
js "try{var f=document.querySelector('#komOv iframe'),w=f&&f.contentWindow;console.log('PROBA komnata '+JSON.stringify({est:!!f,adres:f&&f.src.replace(/.*localhost/,''),igra:w&&w.KURS_IGRA,naruzhu:w&&w.KURS_IGRA_STOP,three:w&&typeof w.THREE}));}catch(e){console.log('PROBA komnata ошибка '+e);}"
sleep 2
adb shell input keyevent KEYCODE_BACK; sleep 5; snap 08-nazad-iz-komnaty
js "__R('posle-nazad');"
sleep 2

# отметка прогресса, закрываем приложение совсем и открываем снова
js "var t='m1_coach',i=VZ_KURS.lib[t].steps.map(function(s){return s.s;}).indexOf('coach');VZ_KURS_INFO.step(t,i,{acc:'proba'});console.log('PROBA progress zapisan '+localStorage.getItem('kursy_fpv_gorod').length);"
sleep 3
adb shell am force-stop $P; sleep 2
adb shell am start -W -n $P/.MainActivity; sleep 45; snap 09-posle-perezapuska
js "console.log('PROBA posle perezapuska '+JSON.stringify({dlina:(localStorage.getItem('kursy_fpv_gorod')||'').length,est:/m1_coach/.test(localStorage.getItem('kursy_fpv_gorod')||''),naruzhu:window.KURS_IGRA_STOP}));"
sleep 3
# кнопка "назад" в холле: игра не закрывается с первого нажатия
adb shell input keyevent KEYCODE_BACK; sleep 2; snap 10-nazad-v-holle
adb shell pidof $P > "$OUT/pid.txt" && echo "приложение работает" >> "$OUT/pid.txt" || echo "ПРИЛОЖЕНИЕ ЗАКРЫЛОСЬ" >> "$OUT/pid.txt"
cat "$OUT/pid.txt"

adb logcat -d > "$OUT/zhurnal-polnyj.txt" 2>&1
grep -E "PROBA" "$OUT/zhurnal-polnyj.txt" | sed -E 's/^.*Msg: //' > "$OUT/otchet.txt"
grep -E "Capacitor|chromium|$P|AndroidRuntime|FATAL" "$OUT/zhurnal-polnyj.txt" | grep -v "Handling local request" | tail -n 600 > "$OUT/zhurnal.txt"
grep -E "Handling local request" "$OUT/zhurnal-polnyj.txt" | sed -E 's/^.*request: //' | sort | uniq -c | sort -rn > "$OUT/fayly.txt"
echo "--- отчёт ---"; cat "$OUT/otchet.txt"
echo "--- ошибки в журнале ---"
grep -E "FATAL|AndroidRuntime: |E Capacitor|Uncaught|ERR_|наружу не ходим|Refused|Unable to open asset" "$OUT/zhurnal.txt" | tail -n 60
gzip -f "$OUT/zhurnal-polnyj.txt"
exit 0
