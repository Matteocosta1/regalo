#!/bin/bash
# Compila un'app per il simulatore, la apre su ogni scena di prove/scene.txt e salva le schermate.
mkdir -p esito && date > esito/tempi.txt
xcrun simctl list runtimes >> esito/simulatori.txt
xcrun simctl list devices available >> esito/simulatori.txt
ID=$(xcrun simctl list devices available | grep -E "iPhone 1[5-9]( Pro)? \(" | head -1 | grep -oE "[0-9A-F-]{36}")
# TELEFONO, se c'è: versione di iOS e modello su cui provare, per esempio «18.6 iPhone-SE-3rd-generation»
if [ -n "$TELEFONO" ]; then
  read -r VERS MOD <<< "$TELEFONO"
  RT=com.apple.CoreSimulator.SimRuntime.iOS-${VERS//./-}
  if [ "$VERS" != 26 ]; then
    xcrun simctl list runtimes | grep -q "$RT" || xcodebuild -downloadPlatform iOS -buildVersion "$VERS" 2>&1 | tail -3 >> esito/simulatori.txt
  else RT=$(xcrun simctl list runtimes | grep -oE "com.apple.CoreSimulator.SimRuntime.iOS-26-[0-9]+" | tail -1); fi
  # senza questa preparazione iOS 18 nel simulatore è lentissimo
  date >> esito/simulatori.txt; xcrun simctl runtime dyld_shared_cache update --all >> esito/simulatori.txt 2>&1 || true; date >> esito/simulatori.txt
  NUOVO=$(xcrun simctl list devices available | grep "Prova (" | head -1 | grep -oE "[0-9A-F-]{36}"); [ -n "$NUOVO" ] && ID=$NUOVO || NUOVO=$(xcrun simctl create Prova "com.apple.CoreSimulator.SimDeviceType.$MOD" "$RT" 2>> esito/simulatori.txt) && ID=$NUOVO
  echo "telefono: $VERS $MOD $RT $ID" >> esito/simulatori.txt
fi
(xcrun simctl boot "$ID"; xcrun simctl bootstatus "$ID" -b) > /dev/null 2>&1 &
xcodebuild -project Regalo.xcodeproj -scheme $APP -configuration Debug -sdk iphonesimulator -destination "id=$ID" -derivedDataPath /tmp/sim $SENZA_FIRMA build > sim.log 2>&1 || { grep -E "error:" sim.log | sed "s#$GITHUB_WORKSPACE/##" | sort -u > esito/errori.txt; tail -30 sim.log >> esito/errori.txt; exit 0; }
wait; date >> esito/tempi.txt
P=$(find /tmp/sim/Build/Products/Debug-iphonesimulator -maxdepth 1 -name "$APP.app")
xcrun simctl install "$ID" "$P"
B=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$P/Info.plist")
xcrun simctl spawn "$ID" log stream --level error --predicate "process == \"$APP\"" > esito/registro-schermate.txt 2>&1 &
LOG=$!
touch /tmp/inizio
grep "^$APP " prove/scene.txt > /tmp/scene.txt
# prove/solo.txt, se c'è, limita le scene
if [ -s prove/solo.txt ]; then grep -Ew "$(tr '\n' '|' < prove/solo.txt | sed 's/|$//')" /tmp/scene.txt > /tmp/scelte.txt; mv /tmp/scelte.txt /tmp/scene.txt; fi
while read -r a scena secondi; do
  xcrun simctl terminate "$ID" "$B" >/dev/null 2>&1 < /dev/null || true
  rm -f /tmp/err.txt; xcrun simctl launch --stderr=/tmp/err.txt "$ID" "$B" -prova "$scena" >> esito/avvii.txt 2>&1 < /dev/null || true
  sleep "$secondi"
  xcrun simctl io "$ID" screenshot --type=png /tmp/s.png >/dev/null 2>&1 < /dev/null || true
  sips -s format jpeg -s formatOptions 82 -Z 1500 /tmp/s.png --out "esito/$scena.jpg" >/dev/null 2>&1 || true
  # gli avvisi di SwiftUI (cicli, stati cambiati mentre disegna) escono qui
  grep -avE "PROVA|^$" /tmp/err.txt 2>/dev/null | sed "s/^/$scena: /" | cut -c1-400 | sort -u >> esito/avvisi.txt || true
  if [ -s prove/solo.txt ]; then
    sample "$APP" 1 -file "esito/$scena-campione.txt" > /dev/null 2>&1 < /dev/null || true
    sleep 5; xcrun simctl io "$ID" screenshot --type=png /tmp/s.png >/dev/null 2>&1 < /dev/null || true
    sips -s format jpeg -s formatOptions 82 -Z 1500 /tmp/s.png --out "esito/$scena-dopo.jpg" >/dev/null 2>&1 || true
  fi
done < /tmp/scene.txt
kill $LOG 2>/dev/null || true
C=$(xcrun simctl get_app_container "$ID" "$B" data 2>/dev/null); for f in "$C"/Library/Caches/pelle3*; do [ -f "$f" ] && sips -s format png "$f" --out "esito/$(basename "$f" .heic).png" > /dev/null 2>&1; done || true
grep -a "PROVA" esito/registro-schermate.txt > esito/note-schermate.txt || true
tail -c 40000 esito/registro-schermate.txt > /tmp/r.txt; mv /tmp/r.txt esito/registro-schermate.txt
find ~/Library/Logs/DiagnosticReports -name "*.ips" -newer /tmp/inizio -exec cp {} esito/ \; 2>/dev/null || true
date >> esito/tempi.txt
