# OBSS 1.b · Detekcija kompleksov QRS

Osnovna in izboljšana izvedba enokanalnega detektorja po članku A. Ligtenberg in M. Kunt,
*A Robust-Digital QRS-Detection Algorithm for Arrhythmia Monitoring* (1983),
str. 273–286, [DOI](https://doi.org/10.1016/0010-4809(83)90027-7).

## Zagon

MATLAB zazna utripe in shrani anotacije. Orodji WFDB `bxb` in `sumstats`
jih nato primerjata z referencami in izračunata metrike. Če so izvozi za obe
različici že pripravljeni, lahko takoj zaženeš drugi korak.

### 1. Detekcija v MATLAB-u

Za trenutno mapo v MATLAB-u izberi koren projekta. Zadošča osnovni MATLAB.
V mapah `mit-bih-arrhythmia/` in `long-term-st/` morajo biti neposredno
datoteke `.hea` in `.dat`. Referenčne datoteke `.atr` potrebuje šele WFDB.

```matlab
run_all()    % 48 zapisov MIT-BIH in 86 zapisov Long-Term ST, obe različici
```

Za vsak posnetek MATLAB izpiše število zaznav. Osnovna različica piše v
`output/baseline/`, izboljšana pa v `output/improved/`. Ponovni zagon prepiše
izbrane izvoze. Datoteka `.asc` vsebuje en indeks na vrstico, `.qrs` pa enake
indekse v binarni obliki WFDB MIT s tipom Q (nerazvrščen utrip). Indeksi se
začnejo pri 0 in so podani pri izvorni frekvenci. Za indeksiranje v MATLAB-u
prištej 1. Funkcija `detect_qrs` z `read_beats` preveri, ali binarni izvoz
vsebuje natanko zaznane indekse.

Za delni zagon izberi enega od naslednjih ukazov.

```matlab
run_all('mit')                       % obe različici na MIT-BIH
run_all('ltst', 'baseline')          % samo osnovna na Long-Term ST
run_all('all', 'baseline')           % samo osnovna na obeh zbirkah
run_improved()                       % enako kot run_all('all', 'improved')
run_improved('mit')                  % samo izboljšana na MIT-BIH
detect_qrs('100')                    % en zapis, osnovna različica
detect_qrs('102', [], 'improved')    % en zapis, izboljšana različica
```

Izbirni preizkus `quick_test` obdela prvih 60 sekund zapisov `100`, `s20011`
in `s30751` z obema različicama. Preveri dekodiranje, zapis dolgih razmikov
in branje izvozov. Grafe prvih desetih sekund in kratke anotacije shrani v
`output/preview/`. Rdeči krogi označujejo zaznave. WFDB teh izsekov ne uporabi.

### 2. Vrednotenje v PowerShellu

Za obe zbirki potrebuješ še datoteke `.atr` poleg pripadajočih `.hea` ter vse
izvoze `.qrs` obeh različic. Če orodji še nista prevedeni, najprej sledi
[navodilom za pripravo WFDB](#priprava-orodij-wfdb). Nato v korenu projekta zaženi

```powershell
.\evaluate_wfdb.ps1
```

Rezultati so v [results/wfdb/summary.csv](results/wfdb/summary.csv).
Za poročilo uporabi vrstice `default`. Za nov izračun metrik iz istih
anotacij ni treba ponovno zagnati detektorjev.

## Metoda in izvedbene odločitve

V `ligtenberg.m` glavna funkcija prikazuje pet korakov iz članka.
Osnovni klasifikator je lokalna funkcija `baseline_classifier`. Izboljšani
klasifikator je v `improved_classifier.m`, kjer so ločeni ocena lokalne
energije, razvrščanje vrhov in ponovno iskanje spregledanih utripov.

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

## Izboljšave klasifikatorja

1. Za vsako sekundo izračunamo maksimum energije. Mediana do devetih
   zaporednih maksimumov (trenutni, štirje prejšnji in štirje naslednji)
   daje lokalno raven S. Središče QRS omejimo na 0,65–1,4 S in središče
   šuma na največ 0,25 S. Pri posodobitvi središča QRS upoštevamo največ
   1,6 S. Tako ena konica težje dvigne prag za preostanek zapisa.
2. Prag je na četrtini razdalje od središča šuma do središča QRS. Nižji
   prag lahko zazna več šibkih utripov, lahko pa tudi poveča število FP.
3. Med vrhovi, ki so manj kot 200 ms narazen, obdržimo močnejšega.
   Razmik ponovno preverimo po interpolaciji položaja utripa.
4. Pri razmiku RR vsaj 500 ms in vsaj 1,65-kratniku lokalne mediane devetih
   intervalov RR znova pregledamo zavrnjene vrhove. Sprejmemo največ enega,
   najmočnejšega nad polovico njegovega prvotnega praga, če je od obeh
   sosedov oddaljen vsaj 260 ms in vsaj 45 % lokalne mediane RR.

Pravila uporabljajo tudi prihodnje vzorce in so namenjena obdelavi posnetkov.
Izbrali smo jih po pregledu napak na istih zbirkah, zato primerjava opisuje
uspešnost na teh podatkih. Za neodvisno oceno bi potrebovali ločene podatke.

## Vrednotenje z WFDB 10.7.0

V [summary.csv](results/wfdb/summary.csv) so skupne metrike za vseh 48 zapisov
MIT-BIH in 86 zapisov Long-Term ST. Za primerjavo uporabi vrstice `default`.
Odstotka sta iz vrstice `Gross` prve tabele programa `sumstats`, izračunana
iz vsot po zbirki. Stolpca `Se` in `Pplus` ustrezata `Q Se` in `Q +P`.

| Zbirka | Različica | TP | FP | FN | Se (%) | +P (%) |
|---|---|---:|---:|---:|---:|---:|
| MIT-BIH | Osnovna | 82 674 | 3 475 | 8 611 | 90,57 | 95,97 |
| MIT-BIH | Izboljšana | 90 966 | 409 | 319 | 99,65 | 99,55 |
| Long-Term ST | Osnovna | 7 429 709 | 49 039 | 1 433 938 | 83,82 | 99,34 |
| Long-Term ST | Izboljšana | 8 849 683 | 113 723 | 13 964 | 99,84 | 98,73 |

### Postopek

Za vsak zapis se izvede `bxb -r RECORD -a atr qrs -l beats.txt shutdown.txt`.
Referenca je `.atr`, izhod detektorja pa `.qrs`. Program `sumstats` ločeno
povzame obe tabeli. V [results/wfdb](results/wfdb/) je za vsako kombinacijo
protokola, zbirke in različice ena datoteka z obema izpisoma.

- `default` uporablja privzeti začetek pri 5 minutah in toleranco 150 ms.
- `full` doda `-f 0` in vključi tudi prvih pet minut. Pri tej nastavitvi
  WFDB pričakovano opozori na nestandardno primerjavo.

Pri zapisu `207` program `bxb` pri vrednotenju celotnega posnetka izpusti
472 oznak v šestih intervalih med `VFON` in `VFOFF`. Toleranca 150 ms
ustreza 38 vzorcem pri 250 Hz in 54 vzorcem pri 360 Hz.

Za vsak zagon nastanejo ločene vmesne tabele v `output/wfdb-*/`. Po preverjanju
vseh kombinacij skripta nadomesti poročila v `results/wfdb/`. Zaznav in
referenc ne spreminja.

### Priprava orodij WFDB

Za evalvacijo potrebujes `bxb.exe` in `sumstats.exe` iz
[paketa WFDB 10.7.0](https://physionet.org/content/wfdb/10.7.0/).
Mapo z obema programoma (npr. `C:\wfdb\bin`) dodaj v uporabniski `PATH`.
V novem PowerShellu v korenu projekta preveri poti in zazeni evalvacijo.

```powershell
Get-Command bxb.exe, sumstats.exe
.\evaluate_wfdb.ps1
```

Pot lahko podas tudi neposredno z `.\evaluate_wfdb.ps1 -Bin "C:\wfdb\bin"`.

## Viri

- [MIT-BIH Arrhythmia Database](https://physionet.org/content/mitdb/1.0.0/) in [Long-Term ST Database](https://physionet.org/content/ltstdb/1.0.0/)
- [WFDB format 212](https://physionet.org/physiotools/wag/signal-5.htm) in [format anotacij](https://physionet.org/physiotools/wag/annot-5.htm)
- [WFDB isqrs](https://physionet.org/content/wfdb/10.7.0/lib/ecgmap.h) in [bxb](https://physionet.org/physiotools/wag/bxb-1.htm)
