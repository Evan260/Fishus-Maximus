FISHUS MAXIMUS: GOOGLE PLAY STORE LISTING PICTURES

The pictures the Google Play store listing needs, ready to upload in Play Console (play.google.com/console). Open the
app, then Store presence > Main store listing > Graphics.

The pictures are made by python tools/phone/make_store_art.py play, which has the game render each scene with its
phone interface (--phone), so they always match the game. Each screenshot shows one feature of the game under a short
caption. The scene is a 20:9 phone screen, 640 by 288 game pixels, and the caption sits in a band above it, drawn by
the game in its own pixel font on its own parchment panel (--store-caption, game/tools/store/caption.gd). The scene and
the caption are both drawn at a whole number of screen pixels to the game pixel (3 on the phone and the 7-inch tablet,
4 on the 10-inch tablet), the words at three times the text's size, and nothing is resized or smoothed, so the caption
stays readable when the store shows the picture at a quarter of its size. Fish swim in and out of view, so the game
waits for a moment when they are apart and leaves out any fish cut off by the picture's edge or hidden behind a
button, a window or the catch banner. Run it again after the art or the interface changes, then look at every
picture.


APP ICON

icon_512.png   512x512, 32-bit PNG, every pixel opaque.
               The game's gilt-head bream leaping clear of the sea at sunset: the icon's 64 pixel tile without its
               rounded corners and dark rim (tools/art/make_icon.py's Android layers laid together), enlarged eight
               times, nearest neighbour. It fills the whole square, because Google rounds the corners and adds the
               shadow itself.
               Meets: 512x512 32-bit PNG, at most 1024 KB (this one is 6 KB).


FEATURE GRAPHIC

feature_graphic_1024x500.png   1024x500, 24-bit PNG, no alpha.
               The harbour at sunset, the boat with the dog in its bow in the middle of the bay and the harbour house
               and lighthouse at the left, with the game's logo over the sky. The harbour is rendered at one screen
               pixel to the game pixel and enlarged twice, and the logo is enlarged by the same two, so the two share
               one pixel size. No badges and no text but the logo.
               Meets: 1024x500, JPEG or 24-bit PNG without alpha.


PHONE SCREENSHOTS (phone_screenshots/, all 1920x1080 landscape, 24-bit PNG)

Upload them in this order; the first three show first on the listing and explain the game: fish, catch, sell.

01_fish_the_bay.png           "Fish the Roman Bay of Naples"
                              A dentex leaps on the line off the rocky shore on a summer morning, the dog watching
                              from the skiff, the sea cave and the watchtower behind and a shoal below.
02_sixty_kinds_of_fish.png    "Catch over sixty kinds of fish"
                              The catch banner hung out over the open bay at golden hour in autumn: a dolphinfish,
                              its weight and grade, new in the logbook, with fish of two shoals swimming either side.
03_sell_in_town.png           "Sell your catch in town"
                              The harbour town's covered street: the fish market, the netmaker, the boatwright and
                              the goldsmith, the harbour board, and townsfolk standing in the street.
04_bigger_boats.png           "Upgrade to bigger boats"
                              The big boat, its lantern lit, off Misenum at dusk, the town and the lighthouse behind
                              and two tuna below.
05_your_logbook.png           "Keep a logbook of every catch"
                              The logbook open at the harbour's page: each fish drawn with how many were caught and
                              the best weight, and 53 of 62 kinds caught.
06_your_pond.png              "Keep prize fish in your pond"
                              The estate's pond in the late afternoon: the villa, the garum works and Vesuvius behind,
                              and six of the pond's fish, a moray among them, swimming apart over the rocks and weed.
07_legendary_fish.png         "Hunt twelve legendary fish"
                              The banner for a legend, the Octopus of Carteia, hung out on the rocky shore at night
                              under the northern lights.
08_seasons_and_weather.png    "Rain and seasons bring new fish"
                              Rain on the Lucrine Lake in autumn: the sailing boat by the oyster posts and the
                              fishermen's cottages, three fish and a turtle below.

The captions are in English only. Each shows the phone interface as the game draws it (the boat's panel, the logbook,
settings and menu, the rowing arrows and the ways of fishing), and none covers it: the caption has its own band.

Meets: 2 to 8 phone screenshots, JPEG or 24-bit PNG without alpha, each side 320 to 3,840 px, 16:9. A game needs at
least three 16:9 landscape screenshots of at least 1920x1080 to be shown in Google Play's game recommendations; all
eight qualify.


TABLET SCREENSHOTS

tablet_7_inch_screenshots/    1920x1080 landscape (16:9), 24-bit PNG
tablet_10_inch_screenshots/   2560x1440 landscape (16:9), 24-bit PNG

Each folder holds the phone's eight pictures, with the same captions, in the same order and under the same names.
The 7-inch pictures are the phone's own. The 10-inch pictures are the same scenes taken at four screen pixels to the
game pixel instead of three, so they show the same view and the same caption, larger.

Meets: up to 8 screenshots for each tablet size, JPEG or 24-bit PNG without alpha, each side 320 to 3,840 px, the long
side at most 2.3 times the short one. They are 16:9, as Google's large-screen guidance asks for a game to be featured
on tablets.


NOT MADE HERE

- The listing's text (app name, short description and full description): listing.txt in this folder.
- The answers for Play Console's App content forms (content rating, data safety, ads, target audience and the rest):
  app_content_answers.txt in this folder.
- A promo video, optional, given as a YouTube link.
- Chromebook and Android XR screenshots, optional.
- The privacy policy page itself, whose address app_content_answers.txt asks for.
