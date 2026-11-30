#!/usr/bin/env bash
# Проверка APK на эмуляторе телефона (запускает GitHub Actions): ставим, выключаем интернет, открываем игру,
# снимаем экран, сворачиваем и возвращаем, собираем журнал. Результат - папка apk/proba (снимки и журнал).
set -u
P=ru.naumov.fpvshkola
OUT=apk/proba
mkdir -p "$OUT"
APK=$(ls apk/gotovo/*.apk | head -1)
snap() { adb exec-out screencap -p > "$OUT/$1.png"; echo "снимок $1"; }

adb install -r "$APK" || { echo "НЕ УСТАНОВИЛОСЬ"; exit 1; }
# интернет выключен: режим полёта + выключены Wi-Fi и мобильные данные
adb shell cmd connectivity airplane-mode enable || true
adb shell svc wifi disable || true
adb shell svc data disable || true
sleep 3
adb shell ping -c 1 -W 2 8.8.8.8 > "$OUT/set.txt" 2>&1 && echo "ВНИМАНИЕ: интернет не выключился" >> "$OUT/set.txt" || echo "интернета нет - так и надо" >> "$OUT/set.txt"
cat "$OUT/set.txt"

adb logcat -c
adb shell am start -W -n $P/.MainActivity
sleep 20; snap 1-zapusk-20s
sleep 40; snap 2-holl-60s
# нажатие по экрану (первое касание включает звук) и "К лифту"
W=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1); echo "экран $W"
adb shell dumpsys window displays | grep -E 'mCurrentRotation|rotation=' | head -2
adb shell input tap 1200 540; sleep 2; snap 3-kasanie
# сворачиваем и возвращаем
adb shell input keyevent KEYCODE_HOME; sleep 6; snap 4-svernuto
adb shell am start -W -n $P/.MainActivity; sleep 8; snap 5-vernulis
# кнопка "назад" в холле: игра не закрывается с первого нажатия
adb shell input keyevent KEYCODE_BACK; sleep 2; snap 6-nazad
adb shell pidof $P > "$OUT/pid.txt" && echo "приложение работает" >> "$OUT/pid.txt" || echo "ПРИЛОЖЕНИЕ ЗАКРЫЛОСЬ" >> "$OUT/pid.txt"
cat "$OUT/pid.txt"

adb logcat -d > "$OUT/zhurnal-polnyj.txt" 2>&1
grep -E "Capacitor|chromium|Console|$P|AndroidRuntime|FATAL" "$OUT/zhurnal-polnyj.txt" | tail -n 400 > "$OUT/zhurnal.txt"
echo "--- ошибки в журнале ---"
grep -E "FATAL|AndroidRuntime|E/Capacitor|Uncaught|ERR_|наружу не ходим|Refused" "$OUT/zhurnal.txt" | tail -n 60
gzip -f "$OUT/zhurnal-polnyj.txt"
exit 0
