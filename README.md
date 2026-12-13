# OBSS 1.b · Detekcija kompleksov QRS

Osnovna izvedba enokanalnega detektorja po članku A. Ligtenberg in M. Kunt,
*A Robust-Digital QRS-Detection Algorithm for Arrhythmia Monitoring* (1983),
str. 273–286, [DOI](https://doi.org/10.1016/0010-4809(83)90027-7).

## Prvi zagon v MATLAB-u

Za trenutno mapo v MATLAB-u izberi korensko mapo tega repozitorija.
Skripte uporabljajo osnovne funkcije MATLAB-a brez dodatnih toolboxov.
Pričakujejo datoteke `.hea`, `.dat` in za evalvacijo še `.atr` neposredno
v mapah `mit-bih-arrhythmia` in `long-term-st`.

```matlab
quick_test
```

Preizkus obdeluje prvih 60 sekund zapisov `100`, `s20011` in `s30751`.
Preveri začetne vzorce, referenčne oznake, zapis dolgih razmikov,
ujemanje ena proti ena in branje izvozov. Za vsak posnetek pokaže deset
sekund okoli prve napake oziroma prvih deset sekund, če napak ni.
Grafe shrani v `output/preview/` skupaj s kratkimi anotacijami.
Navpične črte so reference, krogi pravilne zaznave, križci odvečne zaznave
in kvadrati spregledani utripi. Ti kratki izseki niso za oddajo.

## Celotni posnetki

```matlab
detect_qrs('100')             % en posnetek brez evalvacije
mit = run_all('mit');         % samo 48 posnetkov MIT-BIH
ltst = run_all('ltst');       % samo 86 posnetkov Long-Term ST
```

Namesto zadnjih dveh ukazov lahko obe zbirki obdelaš z enim ukazom.

```matlab
results = run_all();
```

Rezultati so v `output/baseline/`. Ponovni zagon prepiše rezultate izbranih
posnetkov. Datoteka `.asc` vsebuje en indeks na vrstico, `.qrs` njegovo
binarno pretvorbo WFDB MIT s tipom Q (nerazvrščen utrip). Indeksi se začnejo
pri 0 in so podani pri frekvenci izvornega zapisa. Za indeksiranje v MATLAB-u
prištej 1. Funkcija `run_all` ponovno prebere vsak izvoz, preveri enakost
indeksov in ga šele nato primerja z referenco. Izvornih datotek ne spreminja.

- `mit_metrics.csv` in `ltst_metrics.csv` vsebujeta po eno vrstico na zapis.
- `all_summary.csv` vsebuje vsote po zbirkah pri skupnem zagonu. Ločena zagona
  ustvarita `mit_summary.csv` in `ltst_summary.csv`.
- `Se = 100 TP / (TP + FN)` in `Pplus = 100 TP / (TP + FP)`. Skupna odstotka
  se izračunata iz vsot TP, FP in FN. Pri imenovalcu 0 je rezultat NaN.

## Metoda in izvedbene odločitve

1. `load_record.m` dekodira prvi kanal zapisa 212 z dvema ali tremi kanali.
   Ob branju celotnega zapisa preveri tudi kontrolno vsoto iz glave.
2. `ligtenberg.m` uporablja frekvenco članka 250 Hz. MIT-BIH (360 Hz)
   linearno interpolira na 250 Hz in zaznave preračuna nazaj na 360 Hz.
   To je preprosta prilagoditev brez posebnega filtra proti prekrivanju spektra.
3. Filter iz enačbe (1) odšteje dve kaskadi drsečih povprečij (K = 5, L = 200).
   Za časovno poravnavo vrhov upoštevamo zakasnitev kratke veje 4 vzorce.
   Pettočkovni odvod in vsota kvadratov v 15 vzorcih sta centrirana.
4. Maksimume v 15 vzorcih razvrstimo po razdalji do dveh središč.
   Začetni središči sta minimum in maksimum energije v prvih dveh sekundah.
   Uteži za staro središče in nov maksimum sta 0,9 in 0,1.
5. Zadnji korak interpretiramo kot najbližji interpoliran prehod odvoda skozi
   ničlo v okolici ±10 vzorcev. Če ga ni, ohranimo lokacijo energijskega vrha.
6. `evaluate_qrs.m` časovno urejene utripe poveže ena proti ena od začetka
   do konca zapisa. Sprejme največ 150 ms razlike (37 vzorcev pri 250 Hz,
   54 pri 360 Hz). Izbrana toleranca sledi privzeti širini okna WFDB bxb.
   Gre za lastno primerjavo na celotnem zapisu, tudi v prvih petih minutah.
   `read_beats.m` upošteva samo kode utripov po WFDB isqrs.

Ta različica je osnova za poznejšo primerjavo z lastnimi izboljšavami.
Referenčne anotacije so dostopne le pri preverjanju in evalvaciji.

## Viri

- [MIT-BIH Arrhythmia Database](https://physionet.org/content/mitdb/1.0.0/) in [Long-Term ST Database](https://physionet.org/content/ltstdb/1.0.0/)
- [WFDB format 212](https://physionet.org/physiotools/wag/signal-5.htm) in [format anotacij](https://physionet.org/physiotools/wag/annot-5.htm)
- [WFDB isqrs](https://physionet.org/content/wfdb/10.7.0/lib/ecgmap.h) in [bxb](https://physionet.org/physiotools/wag/bxb-1.htm)
