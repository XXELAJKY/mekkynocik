# Mekkynocik

Malý panel v notchi pre macOS (Apple Silicon). Na Macu bez notchu kreslí umelý notch alebo plávajúci panel.

## Etapa 1
- screenshoty uložené do súboru aj do schránky: náhľady, kopírovanie, potiahnutie do inej appky, dvojklik otvorí
  (obrázky zo schránky sa ukladajú v `~/Library/Application Support/Mekkynocik/shots/`, najviac 20)
- história textovej schránky s vyhľadávaním
- vymazanie všetkého na záložke, screenshoty aj po jednom (uložené súbory idú do Koša)
- nastavenia: vzhľad, priesvitnosť, zapnutie a vypnutie funkcií

## Etapa 2
- čo práve hrá (Music, Podcasts, video v Safari a Chrome), prehrať, pauza, predošlá, ďalšia
- farebné podsvietenie notchu: modrá hudba, tyrkysová podcasty
- v notchi pri prehrávaní: ikonka a názov, len ikonka alebo nič
- kliknutie na obal alebo názov otvorí appku, ktorá prehráva (v prehliadači neprepína kartu)

Používa [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter)
(BSD-3-Clause, © Jonas van den Berg a prispievatelia). Opiera sa o neverejné
rozhranie macOS, takže ho budúca aktualizácia systému môže znefunkčniť.

## Etapa 3 (prvá verzia)
- stav appiek Claude a Gemini: fialová pracuje, oranžová čaká na teba, zelená hotovo
- potrebuje povolenie Prístupnosť; číta len názvy tlačidiel, nič neschvaľuje ani neodosiela
- rozpoznávanie je skúšobné a závisí od názvov tlačidiel v daných appkách

## Etapa 4
- diktovanie po slovensky: podržať pravý ⌘, hovoriť, pustiť; počas nahrávania svieti notch na červeno
- model Whisper (cca 630 MB) sa stiahne až po kliknutí, hlas sa neposiela po sieti
- používa [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift) (MIT)

## Počasie a kalendár (0.12.0)
- **Počasie**: dnešný dátum s mestom a menami, ktoré majú meniny, aktuálne počasie, 7 hodín dopredu a 5 dní pod sebou; klik na dátum otvorí kalendár
- mesto sa vyberie v Nastaveniach vyhľadaním, alebo podľa polohy Macu (predvolene Bratislava)
- **Kalendár**: mesiac v strede, stretnutia vybraného a nasledujúceho dňa po stranách; stretnutia s odkazom (Teams, Zoom, Meet, Webex) majú tlačidlo na pripojenie, Teams sa otvorí v appke; klik na stretnutie ukáže detail
- kalendáre sa pridávajú ako ICS adresa (publikovaný kalendár z Outlooku, Google a pod.) v Nastaveniach, appka z nich len číta; opakované stretnutia sa rozbaľujú
- panel je pri týchto záložkách širší, každá záložka sa dá vypnúť

## Panel a osvetlenie
- panel (330 bodov, pri počasí a kalendári širší), výška podľa záložky; naspodku každej záložky sa dá appka ukončiť
- automatické farby podľa hudby a stavu agentov
- ručné osvetlenie s deviatimi farbami a vlastným odtieňom, zapína sa v nastaveniach alebo z ikonky v hornej lište
- pri hraní žiara okolo notchu jemne a nepravidelne pulzuje (nesleduje skutočný zvuk, dá sa vypnúť a nastaviť jej sila); horný pás je pevný
- kde svieti: len notch, horný okraj obrazovky alebo celá horná lišta
- voliteľné spustenie po prihlásení do Macu

## Inštalácia
1. V záložke **Actions** otvor posledný úspešný beh a stiahni `Mekkynocik`.
2. Rozbaľ a presuň `Mekkynocik.app` do Aplikácií.
3. Appka nie je overená Applom. Po prvom pokuse o otvorenie ju povoľ v
   Nastaveniach systému → Súkromie a bezpečnosť → **Aj tak otvoriť**.

## Súkromie
Appka neposiela tvoje údaje po sieti. Sieť používa na stiahnutie modelu reči, na predpoveď počasia (na Open-Meteo sa posielajú len súradnice mesta, nič iné) a na načítanie tvojich ICS kalendárov z adries, ktoré zadáš. Tie adresy sú súkromné a ukladajú sa nešifrované v nastaveniach appky na tvojom Macu, nikdy nie na GitHube. Pri „podľa polohy“ sa názov mesta zistí cez službu Apple. História schránky je nešifrovaný súbor v
`~/Library/Application Support/Mekkynocik/`. Obsah, ktorý iná appka označí ako
súkromný (napr. správcovia hesiel), sa neukladá. Neoznačené heslo sa uložiť môže.

## Zdroje údajov
- Predpoveď: [Open-Meteo](https://open-meteo.com/) (CC BY 4.0)
- Kalendár mien: [slovak-name-days](https://github.com/jozefgrencik/slovak-name-days) (MIT), podľa oficiálneho kalendára

## Zostavenie u seba
`swift test` a `./scripts/build-app.sh`
