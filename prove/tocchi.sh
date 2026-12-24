#!/bin/bash
# Compila un'app per il simulatore e la prova con il dito (prove/tocchi/Tocchi.swift). Note e schermate in esito/.
mkdir -p esito /tmp/tocchi && rm -f /tmp/tocchi/*
xcodebuild -version > esito/simulatori.txt; xcrun simctl list runtimes >> esito/simulatori.txt; xcrun simctl list devices available | grep iPhone >> esito/simulatori.txt
ID=$(xcrun simctl list devices available | grep -E "iPhone 1[5-9]( Pro)? \(" | head -1 | grep -oE "[0-9A-F-]{36}")
if [ -n "$TELEFONO" ]; then
  read -r VERS MOD <<< "$TELEFONO"
  RT=com.apple.CoreSimulator.SimRuntime.iOS-${VERS//./-}
  if [ "$VERS" != 26 ]; then
    xcrun simctl list runtimes | grep -q "$RT" || xcodebuild -downloadPlatform iOS -buildVersion "$VERS" 2>&1 | tail -3 >> esito/simulatori.txt
  else RT=$(xcrun simctl list runtimes | grep -oE "com.apple.CoreSimulator.SimRuntime.iOS-26-[0-9]+" | tail -1); fi
  # senza questa preparazione iOS 18 nel simulatore è lentissimo
  date >> esito/simulatori.txt; xcrun simctl runtime dyld_shared_cache update --all >> esito/simulatori.txt 2>&1 || true; date >> esito/simulatori.txt
  NUOVO=$(xcrun simctl list devices available | grep "Prova (" | head -1 | grep -oE "[0-9A-F-]{36}"); [ -n "$NUOVO" ] && ID=$NUOVO || NUOVO=$(xcrun simctl create Prova "com.apple.CoreSimulator.SimDeviceType.$MOD" "$RT" 2>> esito/simulatori.txt) && ID=$NUOVO
fi
echo "telefono: $(xcrun simctl list devices | grep "$ID")" >> esito/simulatori.txt
(xcrun simctl boot "$ID"; xcrun simctl bootstatus "$ID" -b) > /dev/null 2>&1 &
xcodebuild -project Regalo.xcodeproj -scheme $APP -configuration Debug -sdk iphonesimulator -destination "id=$ID" -derivedDataPath /tmp/sim $SENZA_FIRMA build > sim.log 2>&1 || { grep -E "error:" sim.log | sort -u > esito/errori.txt; tail -30 sim.log >> esito/errori.txt; exit 0; }
wait
P=$(find /tmp/sim/Build/Products/Debug-iphonesimulator -maxdepth 1 -name "$APP.app")
xcrun simctl install "$ID" "$P"
xcrun simctl spawn "$ID" notifyutil -s com.apple.BiometricKit.enrollmentChanged 1; xcrun simctl spawn "$ID" notifyutil -p com.apple.BiometricKit.enrollmentChanged
(while true; do xcrun simctl spawn "$ID" notifyutil -s com.apple.BiometricKit.enrollmentChanged 1; xcrun simctl spawn "$ID" notifyutil -p com.apple.BiometricKit.enrollmentChanged; xcrun simctl spawn "$ID" notifyutil -p com.apple.BiometricKit_Sim.pearl.match; xcrun simctl spawn "$ID" notifyutil -p com.apple.BiometricKit_Sim.fingerTouch.match; sleep 2; done) > /dev/null 2>&1 &
VOLTO=$!
xcrun simctl spawn "$ID" log stream --level default --predicate "process == \"$APP\" AND eventMessage CONTAINS \"PROVA\"" > /tmp/registro.txt 2>&1 &
LOG=$!
# quando lo schermo resta fermo si guarda subito che cosa sta facendo l'app
(N=0; tail -n +1 -F /tmp/registro.txt 2>/dev/null | while read -r R; do case "$R" in *"PROVA BLOCCO"*) [ $N -lt 12 ] && N=$((N+1)) && sudo sample "$(pgrep -nx $APP)" 1 5 -mayDie -file /tmp/pila-$N.txt > /dev/null 2>&1;; esac; done) &
PILE=$!
# se una prova resta ferma per mezzo minuto si guardano tutti i fili dell'app
(N=0; while sleep 10; do [ -f tocchi.log ] && [ $(($(date +%s) - $(stat -f %m tocchi.log))) -gt 25 ] && [ $N -lt 4 ] && P=$(pgrep -nx $APP) && N=$((N+1)) && { grep "Test Case" tocchi.log | tail -1; sudo sample "$P" 1 5 -mayDie; } > /tmp/ferma-$N.txt 2>&1; done) &
FERMA=$!
touch /tmp/inizio
# un telefono appena creato è lento a partire: se le prove non riescono nemmeno a iniziare si riprova
for giro in 1 2 3; do
  (cd prove/tocchi && xcodebuild test -project Tocchi.xcodeproj -scheme Tocchi -destination "id=$ID" -derivedDataPath /tmp/dt -only-testing:Tocchi/${APP}Tocchi > ../../tocchi.log 2>&1)
  grep -qE "failed to initialize for UI testing|failed to launch" tocchi.log || break
  sleep 60
done
kill $VOLTO $LOG $PILE $FERMA 2>/dev/null || true
for f in /tmp/ferma-*.txt; do [ -f "$f" ] && cut -c1-220 "$f" | head -1200 > "esito/$(basename "$f")"; done
for f in /tmp/pila-*.txt; do [ -f "$f" ] && sudo cat "$f" | grep -A70 "com.apple.main-thread" | cut -c1-260 | head -90 > "esito/$(basename "$f")"; done
sed "s/^\(.\{23\}\).*PROVA/\1/" /tmp/registro.txt | tail -400 > esito/registro.txt
grep -E "error:|Test Case|Executed|\*\* TEST" tocchi.log | tail -120 > esito/prove.txt
tail -40 tocchi.log > esito/coda.txt
cp /tmp/tocchi/note.txt esito/ 2>/dev/null || true
for f in /tmp/tocchi/*.png; do sips -s format jpeg -s formatOptions 80 -Z 1300 "$f" --out "esito/$(basename "${f%.png}").jpg" > /dev/null 2>&1 || true; done
find ~/Library/Logs/DiagnosticReports -name "*.ips" -newer /tmp/inizio -exec cp {} esito/ \; 2>/dev/null || true
