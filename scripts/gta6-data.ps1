# Grand Theft Auto VI verisi: GTA Wiki (gta.fandom.com, CC BY-SA) + elle derlenen gizli içerik (scripts/gta6-gizli.ps1) → gta6/ klasörü.
#   & .\scripts\gta6-data.ps1
# Bölümler: benzersiz (gizli) silahlar, silahlar, sırlar/gizemler/gizli yerler, şifreler, hileler, başarımlar, karakterler, araçlar, bölgeler.
. "$PSScriptRoot\rehber-lib.ps1"
. "$PSScriptRoot\wikitable-lib.ps1"
. "$PSScriptRoot\gta6-gizli.ps1"

$API = 'https://gta.fandom.com/api.php'

# Kategorideki sayfalar (alt kategoriler hariç, sayfalı)
function Get-CatMembers([string]$cat) {
  $out = @(); $cont = ''
  do {
    $r = (Get-WikiText "$API`?action=query&format=json&list=categorymembers&cmtype=page&cmlimit=500&cmtitle=$([Uri]::EscapeDataString("Category:$cat"))$cont") | ConvertFrom-Json
    $out += @($r.query.categorymembers | ForEach-Object { $_.title })
    $cont = if ($r.continue.cmcontinue) { "&cmcontinue=$([Uri]::EscapeDataString($r.continue.cmcontinue))" } else { '' }
  } while ($cont)
  $out | Where-Object { $_ -notmatch '^(User|Category|Template):' }
}
# Wiki metnindeki ilk düz paragraf (şablonlar, tablolar, başlıklar atlanır); $sentences cümle sayısı
function Intro([string]$text, [int]$sentences = 2) {
  if (-not $text) { return $null }
  $t = $text -replace '(?s)<ref[^>]*?/>', '' -replace '(?s)<ref[^>]*>.*?</ref>', '' -replace '(?s)<!--.*?-->', ''
  $t = $t -replace '\{\{VI\}\}', 'Grand Theft Auto VI' -replace '\{\{VI\|[^}]*\}\}', 'Grand Theft Auto VI' -replace '\{\{O\}\}', 'GTA Online' -replace '\{\{V\}\}', 'Grand Theft Auto V'
  # Üst düzey şablonları sil (iç içe olanlar dahil)
  $sb = New-Object Text.StringBuilder; $depth = 0
  for ($i = 0; $i -lt $t.Length; $i++) {
    if ($i -lt $t.Length - 1 -and $t.Substring($i, 2) -eq '{{') { $depth++; $i++; continue }
    if ($depth -gt 0 -and $i -lt $t.Length - 1 -and $t.Substring($i, 2) -eq '}}') { $depth--; $i++; continue }
    if ($depth -eq 0) { [void]$sb.Append($t[$i]) }
  }
  foreach ($line in ($sb.ToString() -split "`n")) {
    $l = $line.Trim()
    if (-not $l -or $l -match '^(=|\{\||\||!|\*|#|:|\[\[(File|Category|Image):|__)') { continue }
    $c = Clean-WikiText ($l -replace '\[\[(?:File|Image):[^\]]*\]\]', '')
    if ($c.Length -lt 25) { continue }
    $parts = [regex]::Split($c, '(?<=[.!?])\s+(?=[A-Z"])')
    return (($parts | Select-Object -First $sentences) -join ' ').Trim()
  }
  $null
}
$files = New-Object System.Collections.ArrayList

# ---------------------------------------------------------------- Silahlar (wikinin "Weapons in GTA VI" galerileri)
Write-Host "Silah listesi…"
$wp = (Get-WikiPages $API @('Weapons in GTA VI'))['Weapons in GTA VI']
$CLASS = [ordered]@{
  'Pistols' = @('Tabancalar', 'Pistols', '#e6c13c'); 'Revolvers' = @('Revolverler', 'Revolvers', '#f08a4b')
  'Submachine Guns' = @('Hafif makineli', 'SMGs', '#77c043'); 'Shotguns' = @('Pompalılar', 'Shotguns', '#e5533d')
  'Assault Rifles' = @('Piyade tüfekleri', 'Assault rifles', '#4fa3e0'); 'Tactical Rifles' = @('Taktik tüfekler', 'Tactical rifles', '#5fc7c0')
  'Sniper Rifles' = @('Keskin nişancı', 'Sniper rifles', '#c158d6'); 'Machine Guns' = @('Makineli tüfekler', 'Machine guns', '#b85c38')
  'Launchers' = @('Atarlar', 'Launchers', '#d64f8a'); 'Melee Weapons' = @('Yakın dövüş', 'Melee', '#9aa0a6')
  'Explosives' = @('Patlayıcılar', 'Explosives', '#ff7a45'); 'Kit' = @('Teçhizat', 'Kit', '#8d8d8d')
}
$weaponByLabel = @{}
$weaponList = New-Object System.Collections.ArrayList
$section = $null
foreach ($line in ($wp -split "`n")) {
  $l = $line.Trim()
  if ($l -match '^==\s*([^=]+?)\s*==$') { $section = $Matches[1]; continue }
  if (-not $CLASS.Contains([string]$section) -or $l -notmatch '\|link=') { continue }
  $f = $l.Split('|')[0].Trim()
  $mid = ($l -replace '^[^|]*\|', '' -replace '\|link=.*$', '')
  $isNew = $mid -match '\{\{VI\|sup=y\}\}'
  $label = Clean-WikiText ($mid -replace '\{\{[^}]*\}\}', '')
  if (-not $label) { continue }
  $makers = @([regex]::Matches($mid, '\[\[([^\]|]+)\]\]') | ForEach-Object { $_.Groups[1].Value })
  $maker = if ($makers.Count -ge 2) { $makers[0] } else { '' }
  $img = if ($f -match 'Placeholder') { $null } else { $f }
  if ($img) { [void]$files.Add($img) }
  $stats = @()
  if ($maker) { $stats += , @(@('Üretici', 'Maker'), $maker) }
  $w = [ordered]@{ id = Slug $label; name = $label; file = $img; group = $section; sub = $CLASS[$section][0..1]; stats = $stats; tags = @($(if ($isNew) { 'yeni' })) }
  [void]$weaponList.Add($w)
  $weaponByLabel[$label] = $w
}
Write-Host "  $($weaponList.Count) silah"

# Benzersiz (altın isimli, gizli) silahlar: resim temel silahtan gelir
$uniqueList = foreach ($u in $UNIQUE) {
  $base = $weaponByLabel[$u[1]]
  if (-not $base) { Write-Host "  temel silah bulunamadı: $($u[1]) ($($u[0]))" }
  $missable = $u[5] -match 'KAÇIRILABİLİR'
  $stats = @(); $stats += , @(@('Temel silah', 'Base weapon'), $u[1]); $stats += , @(@('Ne zaman', 'When'), (Bi $u[5] $u[6]))
  [ordered]@{
    id = Slug $u[0]; name = $u[0]; file = $(if ($base) { $base.file }); group = $u[2]
    sub = $(if ($base) { $base.sub } else { @('Benzersiz silah', 'Unique weapon') })
    desc = (Bi $u[3] $u[4]); stats = $stats; tags = @($(if ($missable) { 'kacirilir' }))
  }
}

# ---------------------------------------------------------------- Hileler
Write-Host "Hileler, başarımlar…"
$pp = Get-WikiPages $API @('Cheats in GTA VI', 'Achievements and Trophies in GTA VI')
$cheatList = foreach ($t in (Split-WikiTables $pp['Cheats in GTA VI'])) {
  foreach ($r in (Get-TableRows $t.text)) {
    if ($r.Count -lt 4) { continue }
    $name = Clean-WikiText $r[0]
    $code = (Clean-WikiText $r[3]) -replace '\bUp\b', '↑' -replace '\bDown\b', '↓' -replace '\bLeft\b', '←' -replace '\bRight\b', '→' -replace '\s*,\s*', ' ' -replace '\s+', ' '
    [ordered]@{ id = Slug $name; name = $name; desc = (Clean-WikiText $r[1]); stats = (& { $s = @(); $s += , @(@('Kod (yön tuşları)', 'Code (D-pad)'), "[[k|$code]]"); $s += , @(@('Açmak için', 'To unlock'), (Clean-WikiText $r[2])); $s }) }
  }
}

# ---------------------------------------------------------------- Başarımlar
$TROPHY = [ordered]@{ Platinum = @('Platin', 'Platinum', '#9fd3e6'); Gold = @('Altın', 'Gold', '#e6c13c'); Silver = @('Gümüş', 'Silver', '#c0c0c0'); Bronze = @('Bronz', 'Bronze', '#b8733c') }
$achList = foreach ($t in (Split-WikiTables $pp['Achievements and Trophies in GTA VI'])) {
  $hidden = $t.heading -match 'Hidden'
  foreach ($r in (Get-TableRows $t.text)) {
    if ($r.Count -lt 5) { continue }
    $name = Clean-WikiText $r[1]
    $grade = if ($r[3] -match 'Trophy\|(\w+)') { $Matches[1] } else { 'Bronze' }
    $g = (Clean-WikiText ($r[2] -replace '\{\{G\}\}', '')) + 'G'
    [ordered]@{ id = Slug $name; name = $name; group = $grade; desc = (Clean-WikiText $r[4]); stats = @(, @(@('Puan', 'Gamerscore'), $g)); tags = @($(if ($hidden) { 'gizli' })) }
  }
}

# ---------------------------------------------------------------- Karakterler
Write-Host "Karakterler…"
$charTitles = @(Get-CatMembers 'Characters in GTA VI')
$cp = Get-WikiPages $API $charTitles
# Bilgileri ayrı alt sayfada tutan karakterler: {{/infobox}} → "Ad/infobox"
$subTitles = @($charTitles | Where-Object { $cp[$_] -match '\{\{/infobox\}\}' } | ForEach-Object { "$_/infobox" })
$sub = if ($subTitles.Count) { Get-WikiPages $API $subTitles } else { @{} }
$charList = foreach ($title in $charTitles) {
  $text = $cp[$title]
  if (-not $text) { continue }
  $ib = Get-InfoboxParams $text '/infobox'
  if (-not $ib['image'] -and $sub["$title/infobox"]) { $ib = Get-InfoboxParams $sub["$title/infobox"] 'Infobox' }
  if (-not $ib.Count) { $ib = Get-InfoboxParams $text 'Infobox character' }
  $img = ImageName $ib['image'] $null
  $desc = Intro $text 2
  if (-not $img -and -not $desc) { continue }
  if ($img) { [void]$files.Add($img) }
  $name = $title -replace '\s*\([^)]*\)$', ''
  $stats = @()
  # Lakaplar "*Ad" madde listesi ve {{H:title|ipucu|Ad}} şablonları olarak yazılır → "Ad, Ad"
  if ($ib['aka']) {
    $aka = @(($ib['aka'] -replace '\{\{Small\|[^}]*\}\}', '') -split '\*|\n|<br\s*/?>' | ForEach-Object { Convert-WikiMarkup $_ } | Where-Object { $_ } | ForEach-Object { Clean-WikiText $_ } | Where-Object { $_ } | Select-Object -Unique)
    if ($aka.Count) { $stats += , @(@('Lakabı', 'Also known as'), ($aka -join ', ')) }
  }
  foreach ($k in @('birth date', 'born')) { if ($ib[$k]) { $en = Clean-WikiText $ib[$k]; $stats += , @(@('Doğum', 'Born'), (Bi (TrDate $en) $en)); break } }
  $main = $text -match '\{\{Protagonists\}\}' -or $name -match '^(Jason Duval|Lucia Caminos)$'
  [ordered]@{ id = Slug $name; name = $name; file = $img; desc = $desc; stats = $stats; group = $(if ($main) { 'ana' } else { 'diger' }); rank = $(if ($main) { 0 } elseif ($img) { 1 } else { 2 }) }
}
$charList = @($charList | Sort-Object { $_.rank }, { $_.name })
foreach ($c in $charList) { $c.Remove('rank') }

# ---------------------------------------------------------------- Araçlar
Write-Host "Araçlar…"
$vehTitles = @(Get-CatMembers 'Vehicles in GTA VI')
$vp = Get-WikiPages $API $vehTitles
$VTYPE = [ordered]@{
  car = @('Otomobil', 'Car', '#4fa3e0'); lighttruck = @('SUV / kamyonet', 'SUV / pickup', '#77c043'); heavytruck = @('Ağır vasıta', 'Heavy truck', '#b85c38')
  bike = @('Motosiklet', 'Motorcycle', '#e5533d'); bicycle = @('Bisiklet', 'Bicycle', '#9aa0a6'); boat = @('Tekne', 'Boat', '#5fc7c0')
  heli = @('Helikopter', 'Helicopter', '#c158d6'); plane = @('Uçak', 'Plane', '#e6c13c'); other = @('Diğer', 'Other', '#8d8d8d')
}
$vehList = foreach ($title in $vehTitles) {
  $text = $vp[$title]
  if (-not $text) { continue }
  $ib = Get-InfoboxParams ($text -replace '(?s)<!--.*?-->', '') 'Infobox vehicle'
  $name = Clean-WikiText ($(if ($ib['name']) { $ib['name'] } else { $title }) -replace '\s*\((HD Universe|[^)]*)\)$', '')
  # GTA VI resmini seç (image_label = VI olan sütun), yoksa ilk resim
  $img = $null
  foreach ($n in @('', '2', '3', '4', '5')) { if ($ib["image_label$n"] -match '^\s*VI\s*$' -and $ib["front_image$n"]) { $img = ImageName $ib["front_image$n"] $null; break } }
  if (-not $img) { $img = ImageName $(if ($ib['front_image']) { $ib['front_image'] } else { $ib['image'] }) $null }
  if ($img) { [void]$files.Add($img) }
  $type = ([string]$ib['type']).Trim().ToLowerInvariant()
  if (-not $VTYPE.Contains($type)) { $type = if ($type -match 'heli') { 'heli' } elseif ($type -match 'plane|air') { 'plane' } elseif ($type -match 'boat|sea') { 'boat' } elseif ($type -match 'bike|motor') { 'bike' } elseif ($type -match 'truck') { 'heavytruck' } elseif ($type -match 'car') { 'car' } else { 'other' } }
  $maker = $null
  if ($ib['manufacturer']) {
    $mm = [regex]::Match($ib['manufacturer'], '\[\[([^\]|]+)(?:\|[^\]]*)?\]\]\s*\{\{Small\|\(GTA VI\)\}\}')
    $maker = if ($mm.Success) { $mm.Groups[1].Value } elseif ($ib['manufacturer'] -notmatch 'GTA') { Clean-WikiText ($ib['manufacturer'] -replace '\{\{[^}]*\}\}', '') } else { $null }
  }
  $stats = @()
  if ($maker) { $stats += , @(@('Üretici', 'Maker'), ($maker -replace '\s*\(.*$', '')) }
  if ($ib['capacity']) { $cap = Clean-WikiText ($ib['capacity'] -replace '\{\{[^}]*\}\}', ''); if ($cap -match '^(\d+)') { $stats += , @(@('Koltuk', 'Seats'), $Matches[1]) } }
  [ordered]@{ id = Slug $name; name = $name; file = $img; group = $type; sub = $VTYPE[$type][0..1]; stats = $stats }
}
$vehList = @($vehList | Sort-Object { @($VTYPE.Keys).IndexOf($_.group) }, { $_.name } -Unique)

# ---------------------------------------------------------------- Bölgeler (ilçe ilçe semtler)
Write-Host "Bölgeler…"
$COUNTY = [ordered]@{
  'Vice City' = @('Vice City', 'Vice City', '#e5533d'); 'Vice Beach' = @('Vice Beach', 'Vice Beach', '#f08a4b'); 'Vice-Dale County' = @('Vice-Dale County', 'Vice-Dale County', '#e6c13c')
  'Leonard County' = @('Leonard County', 'Leonard County', '#77c043'); 'Kelly County' = @('Kelly County', 'Kelly County', '#4fa3e0'); 'Ambrosia County' = @('Ambrosia County', 'Ambrosia County', '#5fc7c0')
  'Ambrosia' = @('Ambrosia', 'Ambrosia', '#c158d6'); 'Mariana County' = @('Mariana County', 'Mariana County', '#d64f8a'); 'Leonida' = @('Leonida (genel)', 'Leonida (general)', '#9aa0a6')
}
$locSeen = @{}
$locTitles = [ordered]@{}
foreach ($c in $COUNTY.Keys) { foreach ($t in (Get-CatMembers "Locations in GTA VI in $c")) { if (-not $locSeen.ContainsKey($t)) { $locSeen[$t] = 1; $locTitles[$t] = $c } } }
$lp = Get-WikiPages $API @($locTitles.Keys)
$locList = foreach ($title in $locTitles.Keys) {
  $text = $lp[$title]
  if (-not $text) { continue }
  $ib = Get-InfoboxParams $text 'Infobox location'
  $img = ImageName $ib['image'] $null
  if ($img) { [void]$files.Add($img) }
  $name = $title -replace '\s*\([^)]*\)$', ''
  [ordered]@{ id = Slug $name; name = $name; file = $img; group = $locTitles[$title]; desc = (Intro $text 2) }
}

# ---------------------------------------------------------------- Resimler
Write-Host "Resim adresleri alınıyor ($($files.Count))…"
$urls = Get-WikiImageUrls $API @($files)
$missing = 0
foreach ($x in @($weaponList) + @($uniqueList) + @($charList) + @($vehList) + @($locList)) {
  if ($x.Contains('file')) {
    $u = if ($x.file) { $urls[$x.file] } else { $null }
    if ($u) { $x.image = Thumb $u $(if ($locList -contains $x) { 480 } else { 240 }) } else { $missing++ }
    $x.Remove('file')
  }
}
Write-Host "Resmi olmayan: $missing"

# ---------------------------------------------------------------- Sırlar ve şifreler (elle derlenen)
$secretList = foreach ($s in $SECRETS) {
  $stats = @()
  if ($s[4] -ne '—') { $stats += , @(@('Kazanç', 'Reward'), (Bi $s[4] $s[5])) }
  [ordered]@{ id = Slug $s[1]; name = (Bi $s[0] $s[1]); group = $s[6]; desc = (Bi $s[2] $s[3]); stats = $stats }
}
$codeList = foreach ($c in $CODES) {
  [ordered]@{ id = Slug "kod-$($c[0])-$($c[2])"; name = $c[0]; sub = (Bi $c[1] $c[2]); stats = @(, @(@('İçinden çıkan', 'Loot'), (Bi $c[3] $c[4]))) }
}

$weaponTags = @([ordered]@{ id = 'yeni'; label = @("GTA VI'da yeni", 'New in GTA VI') })
$data = [ordered]@{
  game = 'Grand Theft Auto VI'
  intro = @(
    "Rockstar'ın 19 Kasım 2026'da PS5 ve Xbox Series X|S'e çıkan oyunu: Jason Duval ile Lucia Caminos'un Vice City ve Leonida eyaletindeki hikâyesi. Burada 130'dan fazla gizli (altın isimli) silahın yeri, sırlar, UFO ve hayalet gizemleri, kasa şifreleri, hileler, başarımlar, karakterler, araçlar ve bölgeler var.",
    "Rockstar's game, out November 19, 2026 on PS5 and Xbox Series X|S: Jason Duval and Lucia Caminos in Vice City and the state of Leonida. Here: where to find all 130+ unique (gold-name) weapons, secrets, UFO and ghost mysteries, safe codes, cheats, achievements, characters, vehicles and places."
  )
  sections = @(
    [ordered]@{ id = 'gizli-silahlar'; title = @('Gizli silahlar', 'Unique weapons'); noun = @('silah', 'weapons'); badge = @('130+ altın silah · Yerleri', '130+ gold guns · Locations'); text = @('{n} benzersiz silah: adları altın renkte görünür, ölünce kaybolmaz (her Ammu-Nation dolabından geri alınır). Nerede olduğu, ne zaman alınabildiği ve kaçırılabilir olanlar.', '{n} unique weapons: gold names, kept after death (take them back from any Ammu-Nation locker). Where each is, when you can get it, and which are missable.'); image = 'icon'; groups = (Groups $UNIQUE_GROUPS); tags = @([ordered]@{ id = 'kacirilir'; label = @('Kaçırılabilir', 'Missable') }); items = @($uniqueList) }
    [ordered]@{ id = 'silahlar'; title = @('Silahlar', 'Weapons'); noun = @('silah', 'weapons'); badge = @('Sınıf · Üretici', 'Class · Maker'); text = @('{n} silah ve teçhizat, sınıfına ve üreticisine göre.', '{n} weapons and kit by class and maker.'); image = 'icon'; groups = (Groups $CLASS); tags = $weaponTags; items = @($weaponList) }
    [ordered]@{ id = 'sirlar'; title = @('Sırlar ve gizemler', 'Secrets and mysteries'); noun = @('sır', 'secrets'); badge = @('Easter egg · UFO · Gizli yerler', 'Easter eggs · UFOs · Hidden places'); text = @('{n} sır: Vice City zaman yolculuğu, uzaylı kurtarma, hayalet gemi, gizli cephanelik ve daha fazlası, adım adım.', '{n} secrets: the Vice City time warp, the alien rescue, the ghost ship, the secret armory and more, step by step.'); image = 'none'; groups = (Groups $SECRET_GROUPS); items = @($secretList) }
    [ordered]@{ id = 'sifreler'; title = @('Kasa ve kapı şifreleri', 'Safe and door codes'); noun = @('şifre', 'codes'); badge = @('Kasa · Kapı · Garaj', 'Safe · Door · Garage'); text = @('{n} kasa, kapı ve garaj şifresi ve içinden çıkanlar.', '{n} safe, door and garage codes and what is inside.'); image = 'none'; items = @($codeList) }
    [ordered]@{ id = 'hileler'; title = @('Hileler', 'Cheats'); noun = @('hile', 'cheats'); badge = @('Kod · Açma şartı', 'Code · Unlock'); text = @('{n} hile. Hikâyeyi bitirip hilenin şartını sağladıktan sonra telefonu aç, L1 + R1 basılıyken yön tuşlarıyla kodu gir. Hile açıkken oyun kaydedilmez.', '{n} cheats. After finishing the story and meeting each unlock, open the phone, hold L1 + R1 and enter the code on the D-pad. Saving is disabled while a cheat is on.'); image = 'none'; items = @($cheatList) }
    [ordered]@{ id = 'basarimlar'; title = @('Başarımlar', 'Achievements'); noun = @('başarım', 'achievements'); badge = @('Kupa · Puan · Gizli', 'Trophy · Score · Hidden'); text = @('{n} başarım ve kupa, nasıl alındıklarıyla (gizli olanlar dahil).', '{n} achievements and trophies and how to get them (hidden ones included).'); image = 'none'; groups = (Groups $TROPHY); tags = @([ordered]@{ id = 'gizli'; label = @('Gizli', 'Hidden') }); items = @($achList) }
    [ordered]@{ id = 'karakterler'; title = @('Karakterler', 'Characters'); noun = @('karakter', 'characters'); badge = @('Ana karakterler · Yan karakterler', 'Protagonists · Cast'); text = @('{n} karakter. Hikâyeyle ilgili ayrıntılar spoiler içerebilir.', '{n} characters. Story details may contain spoilers.'); image = 'portrait'; groups = (Groups ([ordered]@{ ana = @('Ana karakterler', 'Protagonists', '#e6c13c'); diger = @('Diğer karakterler', 'Other characters', '#4fa3e0') })); items = @($charList) }
    [ordered]@{ id = 'araclar'; title = @('Araçlar', 'Vehicles'); noun = @('araç', 'vehicles'); badge = @('Tür · Üretici', 'Type · Maker'); text = @('{n} araç, türüne ve üreticisine göre.', '{n} vehicles by type and maker.'); image = 'wide'; groups = (Groups $VTYPE); items = @($vehList) }
    [ordered]@{ id = 'bolgeler'; title = @('Bölgeler', 'Places'); noun = @('yer', 'places'); badge = @('İlçe · Semt', 'County · District'); text = @('{n} yer, Leonida eyaletinin ilçelerine göre.', '{n} places by Leonida county.'); image = 'wide'; groups = (Groups $COUNTY); items = @($locList) }
  )
  guide = @(
    [ordered]@{ title = @('Altın isimli silahlar', 'Gold-name weapons'); text = @("Benzersiz silahı alınca adı altın renkte çıkar ve 'Variants 27 / 130' gibi sayaç görünür. Ölünce ya da tutuklanınca kaybolmaz: herhangi bir Ammu-Nation dolabında temel silahı seç, Üçgen/Y ile Variants listesini aç. Bunlara eklenti takılmaz. Her temel silahın yalnızca bir sürümü üstünde durur.", "Picking up a unique gun shows its name in gold and a counter like 'Variants 27 / 130'. It survives death and arrest: at any Ammu-Nation locker highlight the base weapon and press Triangle/Y for its Variants list. They cannot take attachments, and you carry one version of each base gun.") }
    [ordered]@{ title = @('Kaçırılabilenler', 'Missable ones'); text = @("Oyunda görev tekrarı yok. Donnie's H&L .38 (Don Gone, arabayı yakmadan bagajı aç), Gil's Kalinga .50 (Safe Word), Monty's 1922 (The Missing Link), DWNPLY's K17 (Headliners), Francisco's LMG 6 (VCIA Takedown) ve Pete's KZ-59 görev içinde alınmazsa o kayıtta kaybolur.", "There is no mission replay. Donnie's H&L .38 (Don Gone, open the trunk before burning the car), Gil's Kalinga .50 (Safe Word), Monty's 1922 (The Missing Link), DWNPLY's K17 (Headliners), Francisco's LMG 6 (VCIA Takedown) and Pete's KZ-59 are lost on that save if you skip them.") }
    [ordered]@{ title = @('Silah dolabı ve bagaj', 'Locker and trunk'); text = @('Benzersiz olmayan, yerden alınan silahlar (örneğin bedava roketatar) ölünce kaybolur; kişisel aracının bagajına koy. Kasaları açmak için Focus modunda yeşil yanan kasiyer ya da görevli şifreyi bilir; 2. bölümde el bombası, 3. bölümde yapışkan bomba kasaları patlatır.', 'Non-unique pickups (like a free rocket launcher) are lost on death; stash them in your personal vehicle trunk. In Focus mode the clerk or guard highlighted green knows the safe code; frag grenades (Chapter 2) and sticky bombs (Chapter 3) blow safes open.') }
  )
  footer = @(
    , @('Babuşlar, Rockstar Games ile bağlantılı değildir. Grand Theft Auto VI ve görselleri sahiplerine aittir.', 'Babuşlar is not affiliated with Rockstar Games. Grand Theft Auto VI and its images belong to their owners.')
    , @("Silah, araç, karakter, bölge, hile ve başarım verileri ile görseller GTA Wiki'den (gta.fandom.com, CC BY-SA) alınır. Gizli silah yerleri Output Lag'in benzersiz silah rehberinden, sırlar ve şifreler VicePulse'un oyuncu keşiflerinden derlenip Türkçeleştirildi (Aralık 2026).", "Weapon, vehicle, character, place, cheat and achievement data and images come from the GTA Wiki (gta.fandom.com, CC BY-SA). Unique weapon spots come from Output Lag's unique weapons guide; secrets and codes from VicePulse player discoveries (December 2026).")
  )
}
Write-Rehber -Dir 'gta6' -Data $data -Source 'scripts/gta6-data.ps1' -Description 'Grand Theft Auto VI rehberi: 130+ gizli (altın) silahın yeri, sırlar ve gizemler, kasa şifreleri, hileler, başarımlar, karakterler, araçlar ve bölgeler.'
"gta6 yazıldı: gizli silah $(@($uniqueList).Count), silah $($weaponList.Count), sır $(@($secretList).Count), şifre $(@($codeList).Count), hile $(@($cheatList).Count), başarım $(@($achList).Count), karakter $($charList.Count), araç $($vehList.Count), yer $(@($locList).Count)"
