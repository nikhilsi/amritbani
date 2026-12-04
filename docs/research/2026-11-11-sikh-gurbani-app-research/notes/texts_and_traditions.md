# Sikh daily prayers (Nitnem) and other common banis: texts and traditions

Research date: November 11, 2026. Method note: besides web sources, I pulled the open BaniDB API (Khalis Foundation's Gurbani database, the one behind Sundar Gutka and SikhiToTheMax). Each line it returns carries four flags (`existsSGPC`, `existsMedium`, `existsTaksal`, `existsBuddhaDal`) saying which tradition's version includes it. I computed the line counts, word counts and page ranges below from those flags. Each such figure links to the API endpoint it came from. "Ang" means a page of the Guru Granth Sahib (SGGS). Dasam Granth page numbers come from BaniDB's "Dasam Bani" source and follow the 1,428-page standard edition.

## 1. What is Nitnem, and what are the morning, evening and night banis?

### Takeaway
Under the Akal Takht's Sikh Rehat Maryada (SRM), the required daily minimum is Japji, Jaap and the Ten Savaiye in the morning, Rehras after sunset and Sohila before bed. Most practising Sikhs also recite Chaupai Sahib and Anand Sahib in the morning, giving the "five banis" morning set. Read or heard at a normal pace, the five-bani morning set takes about 60 to 75 minutes, Rehras about 20 to 30, and Kirtan Sohila about 5.

### Cited Findings
**What the SRM requires**
- SRM Article IV.2: in the morning, "the Japji, Jaapu and Ten Sawayyas"; in the evening after sunset, "Sodar Rehras"; at night before bed, "the Sohila". "The morning and evening recitations should be concluded with Ardas." ([SRM English text, sikhs.org](https://mail.sikhs.org/reht2.htm))
- SRM Rehras contents: nine hymns (So Dar), the Benti Chaupai, a Savaiya, a Dohira, "the first five and the last pauris (stanzas) of Anand Sahib", then Mundavani and Salok Mahala 5. ([SRM, sikhs.org](https://mail.sikhs.org/reht2.htm))
- SRM Article IV.1: wake "in the ambrosial hours (three hours before the dawn)", bathe and meditate on Waheguru. ([SRM, sikhs.org](https://mail.sikhs.org/reht2.htm))
- Kirtan Sohila "is not required to be followed by the Ardas." ([Wikipedia: Nitnem](https://en.wikipedia.org/wiki/Nitnem))

**The wider "five banis" practice**
- Some groups read "5 Baani" as the five banis recited at Amrit Sanchar (Japji, Jaap, Tav-Prasad Savaiye, Chaupai, Anand). Many Sikhs, "even the majority of Amritdharis who follow the Sikh Rehat Maryada", recite Chaupai and Anand in the morning anyway. Wikipedia says Damdami Taksal and the AKJ treat them as required. ([Wikipedia: Nitnem](https://en.wikipedia.org/wiki/Nitnem))
- Rakhya De Shabad is an optional set recited before Kirtan Sohila "in certain Taksal and Nihang lineages". ([Wikipedia: Nitnem](https://en.wikipedia.org/wiki/Nitnem))

**Per-bani facts**

| Bani | Scripture | Author | Location | Size (BaniDB, SGPC version) |
|---|---|---|---|---|
| Japji Sahib | SGGS | Guru Nanak Dev Ji (closing salok attributed to Guru Angad) | Ang 1 to 8 | Mool Mantar, opening salok, 38 pauris, closing salok; 385 lines, 2,536 words |
| Jaap Sahib | Dasam Granth (its first composition) | Guru Gobind Singh Ji | DG pp. 1 to 10 | 199 verses in 10 meters; 808 lines, 3,145 words |
| Tav-Prasad Savaiye ("Sraavag sudh") | Dasam Granth, Akal Ustat | Guru Gobind Singh Ji | DG pp. 11 to 13 | 10 savaiye (Akal Ustat verses 21 to 30); 43 lines, 468 words |
| Benti Chaupai (Chaupai Sahib) | Dasam Granth, Charitropakhyan; its Savaiya and Dohra are from the end of Ram Avtar | Guru Gobind Singh Ji | DG pp. 1386 to 1388 (Savaiya and Dohra p. 290) | SGPC: 25 chaupais (verses 377 to 401); 104 lines, 609 words |
| Anand Sahib | SGGS, Raag Ramkali | Guru Amar Das Ji | Ang 917 to 922 | 40 pauris; 211 lines, 1,989 words (short form: pauris 1 to 5 plus 40) |
| Rehras Sahib | Compiled: SGGS plus Dasam Granth | Five Gurus (1, 3, 4, 5, 10) | Ang 8 to 12 (So Dar), DG pp. 1386 to 1388 and 290, Ang 917 and 922, Ang 1429 | SGPC: 309 lines, 2,329 words |
| Kirtan Sohila | SGGS | Guru Nanak (3 shabads), Guru Ram Das (1), Guru Arjan (1) | Ang 12 to 13 | 5 shabads; 55 lines, 488 words |

Sources for the table:
- Japji: 38 pauris, opens with the Mool Mantar, closes with a salok by Guru Angad, "first Bani in Nitnem". It is also chanted at Amrit Sanchar and at cremations. ([Wikipedia: Japji Sahib](https://en.wikipedia.org/wiki/Japji_Sahib)) Ang range, line count, word count and the "Guru Nanak Dev Ji" writer field: [BaniDB bani 2](https://api.banidb.com/v2/banis/2).
- Jaap: first composition of the Dasam Granth, pages 1 to 10, 199 verses, 10 meters. It is recited by the Panj Pyare while preparing Amrit. ([Wikipedia: Jaap Sahib](https://en.wikipedia.org/wiki/Jaap_Sahib)) The last line is numbered "199": [BaniDB bani 4](https://api.banidb.com/v2/banis/4).
- Tav-Prasad Savaiye: part of Akal Ustat ([Wikipedia: Dasam Granth](https://en.wikipedia.org/wiki/Dasam_Granth)). It ends at Akal Ustat verse "10 / 30" ([BaniDB bani 6](https://api.banidb.com/v2/banis/6)). BaniDB also holds a second set, "Tav-Prasad Savaiye (Deenan kee)", Akal Ustat verses 243 to 252, 487 words ([BaniDB bani 7](https://api.banidb.com/v2/banis/7)).
- Chaupai: "the 405th Charitar of the Charitropakhyan"; the Savaiya and Dohra "are not in the Charitropakhyan but at the end of the Ram Avtar". It is recited for protection against "enemies, worries, and afflictions" and at Amrit Sanchar. ([Wikipedia: Chaupai](https://en.wikipedia.org/wiki/Chaupai_(Sikhism))) Rehras contains "a shortened version of Chaupai Sahib (the first 25 stanzas)" ([Wikipedia: Rehras Sahib](https://en.wikipedia.org/wiki/Rehras_Sahib)). Verse numbers: [BaniDB bani 9](https://api.banidb.com/v2/banis/9).
- Anand: Guru Amar Das, Ramkali, Ang 917 to 922, 40 pauris. The full version is part of the Amritdhari pre-dawn Nitnem. The short version (first 5 plus last) is "usually recited at the closing ceremonies" and ends Rehras. ([Wikipedia: Anand Sahib](https://en.wikipedia.org/wiki/Anand_Sahib)) BaniDB keeps one 40-pauri version, the same for all four traditions ([BaniDB bani 10](https://api.banidb.com/v2/banis/10)).
- Rehras So Dar: nine shabads (Asa M1 x4, Gujri M4, Gujri M5, Asa M4 "So Purakh" x2, Asa M5) on Ang 8 to 12 ([BaniDB bani 21](https://api.banidb.com/v2/banis/21)). "Draws on five Gurus" ([Wikipedia: Rehras Sahib](https://en.wikipedia.org/wiki/Rehras_Sahib)).
- Kirtan Sohila: five hymns (Nanak 3, Ram Das 1, Arjan 1). It closes evening services in gurdwaras, is recited at bedtime and is part of funeral services. ([Wikipedia: Kirtan Sohila](https://en.wikipedia.org/wiki/Kirtan_Sohila)) Raags (Gauri Deepaki M1, Asa M1, Dhanasari M1, Gauri Poorbi M4, Gauri Poorbi M5) and Ang 12 to 13: [BaniDB bani 23](https://api.banidb.com/v2/banis/23).

**Recitation and listening times**
- Measured durations from one complete Nitnem recording (Bhai Ranjit Singh Chandan, SikhNet): Japji 20:09, Jaap 22:41, Tav Prasad Savaiye 4:25, Chaupai 6:52, Anand Sahib 17:35, Rehras 26:46, Ardaas 6:00, Sukhmani 1:29:28, Asa di Var 1:30:01. ([SikhNet album](https://play.sikhnet.com/album/nitnem-bhai-ranjit-singh-chandan))
- Published estimates: Rehras 8 to 12 minutes and Kirtan Sohila 5 to 12 minutes ([Wikipedia: Nitnem](https://en.wikipedia.org/wiki/Nitnem)). A prayer guide gives about 60 minutes for the five morning banis and about 20 for Rehras ([gurdwara-sahib.pages.dev](https://gurdwara-sahib.pages.dev/prayers), low-authority site). These conflict: Wikipedia's 8 to 12 minutes for Rehras is well below the 26:46 recording and the word count.

### Inferences
- Dividing the BaniDB word counts by the SikhNet durations gives a paath pace of about 105 to 140 words a minute (Japji 126, Jaap 139, Sukhmani 139, Anand 113, Tav Prasad 106). On that basis:
  - SRM minimum morning (Japji, Jaap, Savaiye; 6,149 words): about 45 to 55 minutes. The SikhNet tracks sum to 47:15.
  - Five-bani morning set (8,747 to 9,204 words depending on Chaupai length): about 60 to 85 minutes. The SikhNet tracks sum to 71:42.
  - Rehras: about 17 to 21 minutes for the SGPC version, up to about 27 to 35 for the Buddha Dal version.
  - Kirtan Sohila: about 4 minutes (SGPC) to 9 minutes (Buddha Dal).
- For the friend who listens while getting ready, the morning set is an hour-plus audio session. Audio and a "continue where I left off" feature probably matter as much as the text.
- The friend's "about 5 groups" lines up with: morning (Nitnem), evening (Rehras), night (Kirtan Sohila), suffering (Dukh Bhanjani Sahib), and peace (Sukhmani Sahib), with the daily Hukamnama alongside. This is my reading of his description, to confirm with him.

### Gaps
- I could not open the SGPC's own SRM pages or PDF (sgpc.net returned only navigation; SikhiWiki returned 403). The SRM quotes are from the sikhs.org English text, a widely mirrored translation, not the SGPC original.
- I found no authoritative source on how long a typical person takes; durations vary with pace and with reading versus singing.
- I could not confirm which Anand Sahib length is recited at Amrit Sanchar (full 40 pauris is commonly stated, but I did not find it in a primary text).

## 2. Which other banis are commonly recited, and which fit "when you are in pain"?

### Takeaway
The best fit for "when you are in pain" is Dukh Bhanjani Sahib ("destroyer of suffering"), a gutka compilation of 34 Guru Arjan shabads recited for illness and hardship. Sukhmani Sahib (peace of mind) and Chaupai Sahib (protection from worries and afflictions) are the next most cited. Beyond those, the common extras are Asa di Var, Ardas, the daily Hukamnama, Barah Maha, Shabad Hazare and Salok Mahalla 9.

### Cited Findings
| Bani | Source and author | Location | Size | Time | Typical use |
|---|---|---|---|---|---|
| Sukhmani Sahib | SGGS, Raag Gauri, Guru Arjan (about 1602) | Ang 262 to 296 | 24 ashtpadis, each opened by a salok; 2,019 lines, 12,395 words | 60 to 90 min; recording 1:29:28 | Peace of mind; read alone or in groups, at home or in a gurdwara |
| Dukh Bhanjani Sahib | Compilation of SGGS shabads, all Guru Arjan (Gauri, Bilaval, Sorath) | Ang 191 to 825 | 34 shabads; 301 lines, 2,136 words | About 15 to 20 min (my estimate) | Illness and hardship |
| Asa di Var | SGGS, Guru Nanak (pauris), saloks of Guru Nanak and Guru Angad, compiled by Guru Arjan in 1604 | Ang 462 to 475 (BaniDB's version starts at Ang 448) | 24 pauris; BaniDB: 758 lines, 5,417 words | Recording 1:30:01 | Morning kirtan (not confirmed) |
| Salok Mahalla 9 | SGGS, Guru Tegh Bahadur | Ang 1426 to 1429 | 57 saloks; 117 lines, 1,076 words | About 8 to 10 min (my estimate) | See gaps |
| Barah Maha (Majh) | SGGS, Raag Majh, Guru Arjan | Ang 133 to 136 | 130 lines, 1,111 words | About 8 to 10 min (my estimate) | Sangrand (first day of each solar month) |
| Shabad Hazare | Compilation of SGGS shabads (Guru Arjan's Majh chaupade, Ang 96 to 97, plus Guru Nanak shabads) | Ang 96 to 795 | 106 lines, 955 words | About 7 to 9 min (my estimate) | Gutka staple |
| Shabad Hazare Patshahi 10 | Dasam Granth, Guru Gobind Singh | DG pp. 709 to 712 | 10 shabads; 89 lines, 786 words | About 6 to 7 min (my estimate) | Gutka staple |
| Ardas | Composed congregational prayer; opening stanza from Var Sri Bhagauti Ji Ki (Chandi di Var), Dasam Granth | DG p. 119 (opening) | BaniDB text: 29 lines, 418 words | Recording 6:00 | Ends morning and evening Nitnem and most ceremonies |

Sources for the table:
- Sukhmani: Guru Arjan, about 1602, Ang 262 to 296, Gauri, 24 ashtpadis each preceded by a salok. It "is believed to bring peace to one's mind" and takes "about 60 to 90 minutes", with groups sometimes reading in turns. ([Wikipedia: Sukhmani Sahib](https://en.wikipedia.org/wiki/Sukhmani_Sahib)) Counts and the "8 / 24" last-line number: [BaniDB bani 31](https://api.banidb.com/v2/banis/31). Recording length: [SikhNet](https://play.sikhnet.com/album/nitnem-bhai-ranjit-singh-chandan).
- Dukh Bhanjani: BaniDB headings are all "Mahalaa 5": Bilaval 14, Sorath 11, Gauri 9 = 34 shabads, Ang 191 to 825 ([BaniDB bani 36](https://api.banidb.com/v2/banis/36)). This matches SikhiWiki's "all the shabads are composed by" Guru Arjan in Gauri, Bilawal and Sorath, as quoted in a search snippet ([SikhiWiki: Dukh bhanjani](https://www.sikhiwiki.org/index.php/Dukh_bhanjani); the page itself returned 403 to me). It is recited "to alleviate any form of ailments or hardship". By tradition the shabads were written when the young Guru Hargobind had smallpox; treat this as a traditional account. ([University of Edinburgh chaplaincy](https://chaplaincy.ed.ac.uk/blogs-podcasts-and-reflections/daily-prayers-and-reflections-archive/3rd-of-april-2020)) Some sites credit Guru Ram Das as well; BaniDB's headings contradict that.
- Asa di Var: Guru Nanak, compiled by Guru Arjan in 1604 with added saloks of Guru Nanak and Guru Angad, Ang 462 to 475, 24 pauris; the present form includes "a few more shabads" of Guru Ram Das ([Wikipedia: Asa di Var](https://en.wikipedia.org/wiki/Asa_di_Var)). BaniDB's version runs Ang 448 to 475 and includes Asa Mahalla 4 shabads, 24 pauris, 44 Guru Nanak saloks and 15 Guru Angad saloks ([BaniDB bani 90](https://api.banidb.com/v2/banis/90)).
- Salok Mahalla 9: 57 stanzas, Ang 1426 to 1429 ([Sikh Dharma International](https://www.sikhdharma.org/?p=67283), via search snippet). The last line is numbered "57" ([BaniDB bani 30](https://api.banidb.com/v2/banis/30)).
- Barah Maha Majh: Guru Arjan, Ang 133 to 136 ([BaniDB bani 27](https://api.banidb.com/v2/banis/27)). It "is recited ceremonially at Sikh congregations or by individuals at their homes on the first day of each of the Indian solar months" (SikhiWiki, via search snippet: [SikhiWiki: Bara Maha Majh](https://www.sikhiwiki.org/index.php/Bara_Maha_Majh); [The Sikh Encyclopedia](https://thesikhencyclopedia.com/bara-maha-majh)). One Gurbani commentary argues Sangrand has no special significance ([search result summary](https://ggspdevlinux.azurewebsites.net/bani/Barahmaha)).
- Shabad Hazare: [BaniDB bani 3](https://api.banidb.com/v2/banis/3) and [BaniDB bani 5](https://api.banidb.com/v2/banis/5).
- Ardas: a "set prayer" whose opening is from Chandi di Var. It has three parts: a fixed opening, a middle that "may vary, be shortened" and can hold personal petitions, and a fixed close that "may not be altered or omitted". It is said standing with folded hands. ([Wikipedia: Ardas](https://en.wikipedia.org/wiki/Ardas)) BaniDB's text opens with "vaar sree bhagautee jee kee, paatisaahee 10" ([BaniDB bani 24](https://api.banidb.com/v2/banis/24)). The opening word "Bhagauti" is disputed: "goddess" or "sword" ([Wikipedia: Dasam Granth](https://en.wikipedia.org/wiki/Dasam_Granth)).
- Other banis listed as optional additions: Aarti (Gagan mein thaal), Sidh Gosti, Ugardanti, Shabad Hazare Patshahi 10, Rakhya De Shabad ([Wikipedia: Nitnem](https://en.wikipedia.org/wiki/Nitnem)). BaniDB's full bani index (about 100 entries, including every raag section and every Vaar) is at [BaniDB banis](https://api.banidb.com/v2/banis).

**Daily Hukamnama (Mukhwak) from Sri Harmandir Sahib**
- The SGPC's hukamnama site publishes the daily Mukhwak with a time stamp, the Nanakshahi date and the ang. It offers Gurmukhi text, Punjabi vyakhya (interpretation), English translation, hukamnama audio, katha audio and a PDF. Example: 12-11-2026, 05:30 AM, Ang 682, Raag Dhanasari, Mahalla 5. ([SGPC hukamnama site](https://hs.sgpc.net/))
- BaniDB's `/v2/hukamnamas/today` endpoint returned the same shabad (Ang 682, Dhanaasree, Guru Arjan Dev Ji, shabadId 2602, 7 lines). Apps can therefore get it as structured data. ([BaniDB hukamnama today](https://api.banidb.com/v2/hukamnamas/today))
- How a hukam is taken (SRM Article VII): read "the hymn that is continuing on the top of the left page... from the beginning", and conclude "with the line in which the name 'Nanak' occurs". ([SRM, sikhs.org](https://mail.sikhs.org/reht3.htm)) At dawn prakash, "a random page is opened" and the first complete verse on the left page becomes the day's mukhwak. ([Wikipedia: Guru Granth Sahib](https://en.wikipedia.org/wiki/Guru_Granth_Sahib))

### Inferences
- A "pain" group could hold Dukh Bhanjani Sahib as its anchor, with Sukhmani Sahib and Chaupai Sahib as companions. Have a Sikh adviser confirm the grouping and label before shipping.
- The Hukamnama is the one item that needs a network call. The rest can be bundled offline, as GitaVani is. A cached "last fetched" hukamnama keeps the offline-first promise.
- Ardas is not scripture in the way the banis are, and its middle part is meant to be personal. An app could show it as text for those who want it, but it should not present it as a fixed Gurbani bani.

### Gaps
- I found no reliable source on Salok Mahalla 9's use at funerals or bhog. Since it sits at Ang 1426 to 1429, it is read near the end of every complete reading of the Granth (my inference from its position).
- Asa di Var being sung in the early-morning kirtan at gurdwaras is widely known, but none of the pages I fetched states it directly.
- The origin of the name "Dukh Bhanjani" (the Dukh Bhanjani Beri tree at Harmandir Sahib) appears only on a low-authority site; unconfirmed.
- Who recites the second Tav-Prasad Savaiye set ("Deenan kee") and when: unconfirmed.

## 3. Where do versions differ between traditions, and how do Gutka apps handle it?

### Takeaway
Four banis vary in length: Rehras, Chaupai, Kirtan Sohila and Aarti. Japji, Jaap, Tav-Prasad Savaiye, Anand Sahib, Sukhmani, Dukh Bhanjani and the other SGGS banis are identical in all four BaniDB versions. The leading app, Khalis's Sundar Gutka, defaults to the SGPC (short) version and offers short, medium, long and extra-long settings tied to the SGPC, AKJ, Damdami Taksal and Buddha Dal. BaniDB encodes this per line, so an app can support it with one setting.

### Cited Findings
**Version sizes I computed from BaniDB per-line flags**

| Bani | SGPC (short) | Medium | Damdami Taksal (long) | Buddha Dal (extra long) |
|---|---|---|---|---|
| Rehras Sahib | 309 lines / 2,329 words | 340 / 2,564 | 442 / 3,216 | 524 / 3,821 |
| Chaupai Sahib (standalone) | 104 / 609 | 104 / 609 | 130 / 786 | 173 / 1,066 |
| Kirtan Sohila | 55 / 488 | 62 / 536 | 87 / 696 | 146 / 979 |
| Aarti | 83 / 684 | 83 / 684 | 62 / 497 | 231 / 1,971 |
| Japji, Jaap, Tav-Prasad Savaiye, Anand, Sukhmani, Dukh Bhanjani, Asa di Var, Salok M9, Barah Maha, Shabad Hazare, Ardas | identical in all four | | | |

Sources: [Rehras](https://api.banidb.com/v2/banis/21), [Chaupai](https://api.banidb.com/v2/banis/9), [Sohila](https://api.banidb.com/v2/banis/23), [Aarti](https://api.banidb.com/v2/banis/22); identical banis: banis [2](https://api.banidb.com/v2/banis/2), [4](https://api.banidb.com/v2/banis/4), [6](https://api.banidb.com/v2/banis/6), [10](https://api.banidb.com/v2/banis/10), [31](https://api.banidb.com/v2/banis/31), [36](https://api.banidb.com/v2/banis/36), [90](https://api.banidb.com/v2/banis/90), [30](https://api.banidb.com/v2/banis/30), [27](https://api.banidb.com/v2/banis/27), [3](https://api.banidb.com/v2/banis/3), [24](https://api.banidb.com/v2/banis/24).

**What the differences are (from the same BaniDB data)**
- **Chaupai.**
  - SGPC and medium run from "Hamree karo haath dai rachhaa" (verse 377) to "Dusht dokh te leh bachaiee" (verse 401).
  - Taksal continues with "Kirapaa karee ham par jagamaataa" plus an Aril, a Chaupai, and the Savaiya "Paae gahe jab te tumare" and Dohra (DG p. 290).
  - Buddha Dal also starts earlier, with the Dohra "Mahaa kaal kee saran je pare" and the preceding chaupais from DG p. 1385, and keeps the closing colophon.
  - In BaniDB's standalone Chaupai, the SGPC version leaves out the Savaiya and Dohra, which the SGPC Rehras does include. ([BaniDB bani 9](https://api.banidb.com/v2/banis/9))
- **Rehras.** The SGPC core is the same in every version: So Dar (Ang 8 to 12), Chaupai 377 to 401, Savaiya and Dohra, Anand Sahib pauris 1 to 5 and 40, Mundavani and Salok M5 (Ang 1429). ([BaniDB bani 21](https://api.banidb.com/v2/banis/21))
  - Medium adds the opening Salok M1 "Dukh daaroo sukh rog bhaiaa" (Ang 469). It also adds a closing pauri "Tithai too samarath jithai koi naeh" and Saloks M5 (Ang 517 to 518, 961 to 962).
  - Taksal adds "Har jug jug bhagat upaiaa" (Ang 451), the longer Chaupai, and further Dohras and Chaupais from other parts of the Dasam Granth (DG pp. 59 to 60, 119, 191, 289, 336 to 337).
  - Buddha Dal adds a Salok M1 from Ang 1291 ("Dhann su kaagad kalam") and more Dasam Granth passages (DG pp. 54 to 59, 73, 546 to 550).
- **Kirtan Sohila.** The SGPC version is the 5 shabads on Ang 12 to 13. ([BaniDB bani 23](https://api.banidb.com/v2/banis/23))
  - Medium adds the salok "Pavan guroo paanee pitaa" (Ang 8, the closing salok of Japji).
  - Taksal also adds protection shabads before Sohila: Sorath M5 "Gur kaa sabad rakhavaare" (Ang 626), a Bilaval M5 shabad (Ang 819), and saloks (Ang 256 and 519). These match the "Rakhya De Shabad" practice ([Wikipedia: Nitnem](https://en.wikipedia.org/wiki/Nitnem)).
  - Buddha Dal also adds a pauri (Ang 652), the Mool Mantar with Japji's first salok, and the closing stanzas of Jaap Sahib.

**Anand Sahib in the morning**
- The SRM's morning list does not include Anand Sahib at all. The SRM uses the six-pauri form (first five plus last) in Rehras, before Sadharan Paath and at the start of Akhand Paath (Articles IV, VIII(e), X). ([SRM IV, sikhs.org](https://mail.sikhs.org/reht2.htm); [SRM VIII and X, sikhs.org](https://mail.sikhs.org/reht3.htm))
- The full 40 pauris are "part of the Nitnem (daily prayers)" Amritdharis read before dawn ([Wikipedia: Anand Sahib](https://en.wikipedia.org/wiki/Anand_Sahib)). Damdami Taksal's etiquette page names Anand Sahib as part of daily Nitnem ([Damdami Taksal: Gurbani da Adab](https://damdamitaksal.com/code-of-conduct/gurbani-da-adab)).

**How Gutka apps handle it**
- Khalis's support article on Sundar Gutka gives four settings ([Khalis: why different baani lengths](https://khalis.freshdesk.com/support/solutions/articles/63000260961-why-do-we-have-different-baani-lengths-)):
  - Short: "the minimum SGPC/Akaal Takht standard".
  - Medium: "Typically read by followers of the Akhand Keertani Jatha and others".
  - Long: "Typically read by followers of Damdami Taksaal and others".
  - Extra long: "Most popular amongst followers of Buddha Dal".

  The article also says versions from sampardas excommunicated by the Akal Takht are excluded, and that every setting meets at least the SGPC standard.
- Default: "We, as a standard, follow SGPC versions of Rehras Sahib". Users change it in settings. ([Khalis: why Rehras is incomplete](https://khalis.freshdesk.com/support/solutions/articles/63000256145-why-are-rehras-sahib-and-other-banis-are-incomplete-))
- **Conflict:**
  - The Sundar Gutka App Store listing says the setting "effects Aarti, Rehras, Chaupai and Kirtan Sohila". It also says banis "are the same as Taksal Sundar Gutka if bani length setting is set to medium (except Aarti...)", and that the app was "originally modeled after the Buddha Dal Sundar Gutka". ([App Store: Sundar Gutka](https://apps.apple.com/us/app/sundar-gutka/id431446112))
  - So Khalis's own sources disagree on whether "medium" or "long" matches the Taksal gutka.
- The AKJ says it follows the SGPC's Panthic Rehat Maryada, per a Wikipedia summary in search results ([Wikipedia: Akhand Kirtani Jatha](https://wikipedia.com/wiki/Akhand_Kirtani_Jatha)). That sits awkwardly with Khalis mapping "medium" (longer than the SGPC version) to the AKJ.
- A Sikh Q&A site says all gutkas contain the same banis and the variation is mainly in Rehras, where "some Gutkas add a couple of extra Shabads" ([SikhAnswers](https://sikhanswers.com/in-some-gutkas-why-are-the-banis-and-ardaas-longer-than-normal)). A Reddit thread claims Taksal and sant samaj recite the long Sohila while "missionaries and SGPC" use the short one; anecdotal ([r/Sikh via redlib](https://redlib.nohost.network/r/Sikh/comments/1fx1j2y/short_vs_long_rehras_sahib_and_kirtan_sohila)).

**Dasam Granth authenticity debate (affects Jaap, Savaiye, Chaupai and the Ardas opening)**
- Charitropakhyan (the source of Chaupai) is "the largest and most controversial part of the Dasam Granth". The authorship question "has [not] been satisfactorily resolved". After 1947 the SGPC stopped installing the Dasam Granth in its gurdwaras. ([Wikipedia: Dasam Granth](https://en.wikipedia.org/wiki/Dasam_Granth)) The SRM itself includes Jaap, the Savaiye and Chaupai in Nitnem ([SRM, sikhs.org](https://mail.sikhs.org/reht2.htm)).

### Inferences
- Simplest respectful design: default to the SGPC (Akal Takht) version, matching the SRM and Sundar Gutka, with one "bani length" setting (short, medium, long, extra long) that only affects Rehras, Chaupai, Kirtan Sohila and Aarti. Label each by tradition, as Khalis does, not "short" versus "complete". BaniDB's flags make this a data filter, not four copies of the text.
- Because Khalis's own pages disagree about medium and long, the labels should be checked with the friend or a Sikh adviser before shipping.
- An app built on the SRM's banis will draw no objection from mainstream Sikhs. A minority who reject parts of the Dasam Granth may skip Chaupai, so letting users hide banis from their daily list avoids taking a side.

### Gaps
- I did not find AKJ or Damdami Taksal publications that define their Rehras and Sohila lists directly. The tradition labels rest on Khalis's mapping and BaniDB's flags.
- I did not verify other apps (iGurbani, Gurbani Nitnem, Nitnem Gutka) beyond search snippets, so I can't say how widely the four-length model is copied.

## 4. How is the Guru Granth Sahib organized, and is a full-Granth reader a daily need?

### Takeaway
The Guru Granth Sahib has 1,430 angs: an opening liturgical section (Ang 1 to 13), 31 raag sections (Ang 14 to 1352), and closing sections (Ang 1353 to 1430). Daily practice runs on the Gutka (prayer-book) banis plus the Hukamnama. Reading the whole Granth (Sehaj Paath) is a separate, slower practice served by dedicated apps. A full-Granth reader is a plausible later addition, not the daily tool.

### Cited Findings
- 1,430 angs and 5,894 shabads. Three sections:
  - Introductory: Mool Mantar, Japji, So Dar (Rehras), Sohila.
  - The raag body: in each raag the Gurus come first in chronological order, then the bhagats, with forms such as Vaar, Chhant, Ashtpadi, Pehre, Var Sat, Bara Maha and Thithi.
  - A post-raag section: Salok Sahaskriti, Gatha, Phunhe, Chaubole, saloks of Kabir and Farid, Savaiye of the Gurus and 11 Bhatts, saloks of five Gurus, Mundavani, Ragmala.

  ([Wikipedia: Guru Granth Sahib](https://en.wikipedia.org/wiki/Guru_Granth_Sahib))
- Hymn counts by Guru: Nanak 974, Angad 62, Amar Das 907, Ram Das 679, Arjan 2,218, Tegh Bahadur 116. Wikipedia's own counts are inconsistent: 31 raags in one place and 60 in another; 14 versus 13 Hindu sants. ([Wikipedia: Guru Granth Sahib](https://en.wikipedia.org/wiki/Guru_Granth_Sahib))
- Script and languages: Gurmukhi script; languages include Punjabi, Lahnda, Sanskrit, Braj Bhasha, Persian and Arabic, often called "Sant Bhasha" ([Wikipedia: Guru Granth Sahib](https://en.wikipedia.org/wiki/Guru_Granth_Sahib)).
- BaniDB section page ranges ([BaniDB raags](https://api.banidb.com/v2/raags)):
  - Opening: Jap 1 to 8, So Dar 8 to 10, So Purakh 10 to 12, Sohila 12 to 13.
  - 31 raags from Siree Raag 14 to 93 through Jaijaavantee (listed as 1352 to 1359, which overlaps the next section; probably a data error).
  - Closing: Salok Sehskritee 1353 to 1360, Gaathaa 1360 to 1361, Phunhay 1361 to 1363, Chaubolas 1363 to 1364, Salok Kabeer 1364 to 1377, Salok Fareed 1377 to 1385, Svaiyay 1385 to 1410, Salok Vaaraan Thay Vadheek 1410 to 1424, Salok Mahalla 9 1426 to 1429, Mundavani 1429, Raagmala 1429 to 1430.
- Reading the whole Granth, per the SRM:
  - Sadharan (intermittent) Paath: a full reading "in one or two months or over a longer period", preceded by Anand Sahib (six pauris) and Ardas (Article VIII). ([SRM, sikhs.org](https://mail.sikhs.org/reht3.htm))
  - Akhand Paath: non-stop, "takes forty-eight hours", must be clear and correct (Article IX). ([SRM, sikhs.org](https://mail.sikhs.org/reht3.htm))
- Sehaj Paath (also Sadharan Paath) is a reading "from beginning to end, with no time-limit for completion", by one or more readers ([Wikipedia: Sadharan Paath](https://en.wikipedia.org/wiki/Sadharan_Paath)).
- Dedicated Sehaj Paath apps exist: Khalis Sehaj Path (a separate app from Sundar Gutka), My Sehaj Paath, Guru Reader (page tracker), Gurbani Darpan, Abhyas ([App Store: Khalis Sehaj Path](https://apps.apple.com/us/app/id6752426194); [App Store: My Sehaj Paath](https://apps.apple.com/us/app/my-sehaj-paath/id6446604466); [App Store: Guru Reader](https://apps.apple.com/cy/app/guru-reader/id6450375415)).
- Sundar Gutka itself handles long banis with saved position ("Sukhmani Sahib and Asa Ki Vaar"), bookmarks and a daily streak, and leaves Sehaj Paath to the separate app ([App Store: Sundar Gutka](https://apps.apple.com/us/app/sundar-gutka/id431446112)).
- Large SGPC-organized Sehaj Paath events happen; for example, a bhog of 35,000 Sahaj Paths was planned at Anandpur Sahib for the 350th martyrdom anniversary of Guru Tegh Bahadur ([Tribune](https://www.tribuneindia.com/news/punjab/sgpc-holds-bhog-of-sahaj-path-at-baba-bakala), via search summary).

### Inferences
- The friend's request (a morning set, an evening set, one for pain) is a Gutka use case. Khalis splitting Sehaj Paath into its own app suggests the two are different products. A V1 that holds only the Gutka banis plus the Hukamnama would meet the request. A full 1,430-ang reader with a Sehaj Paath tracker could come later.
- The SGGS text is large but structured by ang and raag, so a later reader could reuse GitaVani's "chapter, then detail" navigation with raag sections as chapters and angs as pages.

### Gaps
- I did not measure the full SGGS text size (line count or file size in BaniDB). Doing so needs 1,430 ang requests.
- No usage data found on how many daily Nitnem users also do Sehaj Paath.

## 5. What maryada affects how an app presents Gurbani?

### Takeaway
The biggest practical constraint is textual accuracy. In 2022 the Akal Takht had about 21 Gurbani apps checked, found errors (many in the Nitnem text), and ordered fixes. The SGPC then said private developers "will have to seek permission" before launching Gurbani apps and that it would supply a correct database. Other design-relevant norms: full honorific names, no extraneous material mixed into Gurbani, careful reading pace, attributed translations, and no commercial use of Gurbani. I found no official ruling on ads specifically.

### Cited Findings
**Accuracy and permission**
- May 2022: "around 21 web applications have come under scanner of the Akal Takht" for Gurbani text with "grammatical errors". The SGPC was told to have them "rectified within a month" or take legal action. In the same case, a US resident was declared tankhaiya for altering verses (extra punctuation and dots) and publishing copies online. ([Tribune, May 4, 2022](https://www.tribuneindia.com/news/punjab/taking-stance-against-gurbani-distortion-akal-takht-declares-us-based-sikh-tankhaiah-391480))
- July 2022: an SGPC panel, set up on the Akal Takht's direction, found most apps had "misspelt or wrong pronunciation of the holy script". SGPC president Harjinder Singh Dhami said: "Private developers will have to seek permission before launching their apps" and "The SGPC will provide them correct version of Gurbani data base". The SGPC planned its own Gurbani, Nitnem and gutka database under senior granthis, and its own app. ([Tribune, July 7, 2022](https://tribuneindia.com/news/sgpc-to-launch-app-for-gurbani-410111))
- iGurbani's listing says the developer "found some errors in Gurbani database that we got from the existing database on the internet" and removed a section until corrected (per search summary; [App Store: iGurbani](https://apps.apple.com/us/app/igurbani/id569235977?uo=4)).
- The SGPC has also written to AI platforms about wrong Gurbani and history information ([Tribune](https://www.tribuneindia.com/news/amritsar/sgpc-writes-to-ai-platforms-raises-concern-over-wrong-information-on-gurbani-sikh-history)). In January 2026 United Sikhs asked the Akal Takht to review "Sikh GPT" after finding fabricated Gurbani lines ([Asia Samachar, Jan 25, 2026](https://asiasamachar.com/2026/01/25/sikh-gpt-raises-alarm-after-inaccuracies-found-in-gurbani-content/)).
- An Akal Takht directive bars granthis and ragis from reading off mobile phones during Akhand Paath or kirtan: "The Gurbani verses must be crammed and devotionally delivered instead of using the screen" (search snippet; [Singh Station](https://singhstation.net/akal-takht-bars-granthis-ragis-from-using-mobiles-while-on-duty); [Sikh Siyasat](https://sikhsiyasat.net/jathedars-prohibit-use-of-mobile-phones-during-paathkirtan-by-granthisragis/amp)). It covers on-duty readers, not personal devotion.

**Handling and commerce**
- The SGPC objected to Amazon and other sites selling Gutka Sahib online, because respect "cannot be maintained at their stocking stores" and in courier transit ([SGPC](https://sgpc.net/matter-of-online-sale-of-gurbani-gutka-sahib-by-amazon/); year not shown on page).
- The SGPC opened a probe into an incense company "using Gurbani verses... for commercial interests" (headline only; the page returned 404: [SGPC](https://sgpc.net/issue-of-using-gurbani-verses-by-incense-stick-company-for-commercial-interests)).

**Reading and presentation norms (SRM and Damdami Taksal)**
- SRM rules:
  - Reading so fast that listeners cannot follow "amounts to irreverence to the Scriptures" (IX(a)).
  - Reading "other Scriptural texts side by side with or in the course of" a paath is contrary to gurmat (IX(c)).
  - Kirtan is limited to Gurbani and the works of Bhai Gurdas and Bhai Nand Lal, with no extraneous refrains (VI(c), (d)).
  - Source: [SRM, sikhs.org](https://mail.sikhs.org/reht3.htm)
- Damdami Taksal etiquette, relevant parts:
  - Phones and tablets used for Gurbani "should be sanitized before use and where possible Gutka Sahibs used instead".
  - "Only Gurbani recordings that are Shudh [correct] should be listened to", and recordings deserve the respect given to pothis.
  - Gurbani should be "lovingly printed correctly".
  - Avoid dismissive terms such as "Gutka-Gatka" or "Pothi-Paathi".
  - Source: [Damdami Taksal: Gurbani da Adab](https://damdamitaksal.com/code-of-conduct/gurbani-da-adab)
- Honorific naming in the reference database: BaniDB titles banis "Japji Sahib", "Sukhmani Sahib", "Dukh Bhanjani Sahib". The scripture is "Sri Guru Granth Sahib Ji" and authors are "Guru Nanak Dev Ji", "Guru Gobind Singh Ji". ([BaniDB banis](https://api.banidb.com/v2/banis); [BaniDB bani 2](https://api.banidb.com/v2/banis/2))
- Translation labelling: the SGPC labels its Punjabi text "vyakhya" (interpretation), shown under the Gurmukhi original ([SGPC hukamnama site](https://hs.sgpc.net/)). BaniDB credits every translation to a named translator key per line, with three English translations for SGGS lines ([BaniDB bani 2](https://api.banidb.com/v2/banis/2)).
- Ik Onkar: "ੴ" is encoded as one Unicode character, U+0A74, and opens the Mool Mantar and the Guru Granth Sahib ([Wikipedia: Ik Onkar](https://en.wikipedia.org/wiki/Ik_Onkar)). BaniDB's Unicode text uses ੴ. Its legacy font-encoded field uses "<>" for the same symbol, which only renders in the matching Gurbani font. ([BaniDB bani 2](https://api.banidb.com/v2/banis/2))
- Hukam procedure: looking at a page without reading the full prescribed hymn is contrary to gurmat (SRM VII(a)) ([SRM, sikhs.org](https://mail.sikhs.org/reht3.htm)).

### Inferences
- Source the text from a vetted database (BaniDB, which Khalis maintains; or an SGPC database if one exists) and never hand-edit or OCR it. Transcription errors are what drew the Akal Takht's action.
- The 2022 "seek permission" statement may affect a public release. Ask the SGPC's Dharam Prachar Committee whether it applies to an app that reuses BaniDB's text, and get the answer in writing.
- No ads, no tracking, and no commercial upsell beside Gurbani fit the SGPC's stance against commercial use, and they match what the friend dislikes about YouTube. GitaVani's free, ad-free model already fits.
- Keep Gurbani separate from GitaVani's Gita content (a separate app, not a new tab). This follows the SRM's concern with mixing other scriptures into a paath. It is my inference, not a stated rule for apps.
- Use full honorifics in titles and author names, matching BaniDB. Show Gurmukhi first, with transliteration and translation beneath and the translator's name on each translation. Call translations "translation" or "interpretation", never "meaning". Render ੴ from the single Unicode character in a font that supports it.
- Audio playback speed controls and any "random shabad" feature touch the SRM's pace and Hukam rules. Ask an adviser before building either; a "daily Hukamnama from Harmandir Sahib" avoids the random-hukam question entirely.

### Gaps
- I found no Akal Takht or SGPC ruling specifically on ads next to Gurbani in apps.
- I could not find whether the 2022 permission requirement was ever made formal, what the process is, or whether the SGPC database was released. No reporting after July 2022 surfaced.
- I found no source stating a "Gurmukhi first" rule for digital display. It is the convention in the SGPC and BaniDB outputs I saw.
- Rules on device placement and head covering are personal practice. Apart from the Taksal's phone-sanitizing note, I found nothing that changes app design.

## 6. Which languages and scripts do users expect?

### Takeaway
The baseline is Gurmukhi (Unicode) original text, with Roman transliteration, Devanagari (Hindi) transliteration, English translation and Punjabi teeka (explanation). Shahmukhi (Urdu-script) transliteration, IPA, Spanish translation and larivaar (unspaced) display are common extras. BaniDB supplies all of these, and Sundar Gutka exposes them.

### Cited Findings
- BaniDB fields per line ([BaniDB bani 2](https://api.banidb.com/v2/banis/2); [BaniDB bani 4](https://api.banidb.com/v2/banis/4)):
  - Gurmukhi Unicode, a legacy ASCII-font encoding, and larivaar (words joined).
  - Transliterations: English (Roman), Hindi (Devanagari), IPA, Urdu (Shahmukhi).
  - Translations: English (three keys for SGGS lines: `bdb`, `ms`, `ssk`; only `bdb` for Dasam Granth lines such as Jaap Sahib); Punjabi (`ss`, `ft`, `bdb`, `ms`); Spanish (`sn`). The Hindi translation field was empty for the lines I checked.
  - Visraam (pause) markers from two sources (`sttm`, `igurbani`).
- Sundar Gutka offers Romanized, Hindi, Shahmukhi and IPA transliteration; English, Punjabi and Spanish translations; a "Larivaar option" with "Larivaar Assist"; font, theme and size settings; synchronized audio from "multiple renowned artists"; and customizable reminders ([App Store: Sundar Gutka](https://apps.apple.com/us/app/sundar-gutka/id431446112)).
- The SGPC's Hukamnama is published in Gurmukhi, Punjabi vyakhya and English, with audio and katha ([SGPC hukamnama site](https://hs.sgpc.net/)).
- BaniDB bani titles come with English, Hindi, IPA and Urdu transliterations ([BaniDB banis](https://api.banidb.com/v2/banis)).

### Inferences
- The BaniDB translator keys probably map to: `ms` Manmohan Singh, `ssk` Sant Singh Khalsa, `ss` Prof. Sahib Singh's Punjabi teeka, `ft` the Faridkot Teeka, `bdb` BaniDB's own. These are inferred from the key names and the text style, not confirmed. They matter for crediting each translation correctly.
- For a diaspora user who listens while getting ready, Gurmukhi plus Roman transliteration plus one English translation, with large readable type and synced audio, is likely the core. Devanagari would serve Hindi readers (relevant given GitaVani's audience). The friend should confirm which he uses.
- Visraam markers help people read along correctly and are a low-cost addition that respects the "shudh" recitation concern.

### Gaps
- I found no survey of which scripts or translations users actually prefer.
- BaniDB's licence and terms for bundling its text offline in an MIT-licensed app were not in my scope and are unverified. They need checking before any build.
- Audio sources and their licensing (the friend's main use) were not covered here.
