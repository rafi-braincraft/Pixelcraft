nonisolated extension Briefs {
    static let moments: [(String, String, String)] = [
        ("Wedding", "elegant,luxe,natural", """
        Save the Date|Save the date|Emma & Noah|are getting married by the lake.|Invitation to follow|14 June 2027||lake,aisle,petals|i
        Wedding Invitation|Together with their families|Clara & Leon|invite you to celebrate their wedding with dinner and dancing.|Villa Rosa, four o'clock|Saturday, 5 September||aisle,petals,drapes|i
        Garden Wedding|Join us outside|Mia & Jonas|Flowers in the hair, grass under the shoes.|The old orchard|22 May, 3 PM||meadow,aisle,petals|i:natural,elegant
        Engagement|She said yes|We're engaged|One question, one answer, many tears.|Drinks on Friday|Friday, 7 PM||ring,lake,bouquet|i:elegant,luxe
        Wedding Menu|Bon appétit|Our menu|With love from the kitchen.|||Tomato and burrata = I;Pumpkin soup = II;Trout with almonds = III;Lemon sorbet = IV;Wedding cake = V|drapes,petals|m:elegant,luxe
        Wedding Day Plan|The day|How it goes|Follow the music if you get lost.|||15:00 = Ceremony;16:00 = Cake and coffee;18:00 = Dinner;20:00 = First dance;24:00 = Late soup|aisle,petals|h:elegant,natural
        Thank You Wedding|With all our hearts|Thank you|For coming, dancing and crying with us.|Clara and Leon|♥||aisle,petals,bouquet|i:elegant,natural
        Bridal Party|One last thing|Be my bridesmaid?|You've seen me cry over less.|Say yes|Yes?||bouquet,petals,ring|i:playful,elegant
        Anniversary Party|Twenty five years|Still dancing|Come and raise a glass to Ruth and Karl.|Garden house, six o'clock|3 August||stars,drapes,bouquet|i:luxe,elegant
        Civil Ceremony|Small and simple|Ida & Sam|Ten chairs, two rings, one long lunch.|Town hall|11 March, noon||street,ring,bouquet|i:clean,elegant
        Reply Card|Kindly reply|Will you come?|Please let us know by the first of May.|Write to us|By 1 May||petals,aisle,drapes|i:elegant,natural
        """),
        ("Birthday", "playful,bold,retro,elegant", """
        Happy Birthday|Hip hip|Happy birthday|Eat the cake first today.|Have a great one|Hooray|Cake;Candles;Naps|cake,balloons,gift|n
        Birthday Invite|You're invited|Lena turns seven|Cake, games and a treasure hunt.|Reply by Friday|Sat 4 June|Cake;Games;Treasure hunt|balloons,hat,cake|i:playful
        Turning Thirty|Oh no|Thirty, somehow|Come help me ignore it.|Bring music|SAT 9 PM|Drinks;Dancing;Denial|balloons,juice,speaker|e:bold,retro
        Birthday Dinner|A small table|Dinner for my birthday|No gifts. Bring a story.|Reply soon|12 October||table,drapes,candle|i:elegant,luxe
        Surprise Party|Shhh|It's a surprise|Be there at seven. Be very quiet.|Tell no one|7 PM sharp|Park far away;Lights off;Then scream|gift,hat,balloons|e:playful,bold
        Milestone Fifty|Half a century|Fifty and fabulous|Good wine and people get better.|Join the party|24 AUG|Wine;Friends;Old photos|stars,trophy,cake|e:luxe,retro
        Belated|Oops|Sorry I'm late|The wish is still warm.|Better late|1 day late|Late;But honest;With cake|cupcake,cake,gift|n:playful,retro
        Birthday Deal|It's our birthday|We're five|You get the presents.|Unwrap it|5 days, 50%|Five days;Free cake;Good music|gift,cake,balloons|s:playful,bold
        First Birthday|One candle|Look who's one|There will be cake in the hair.|Come at three|Sun 2 May|Cake;Bubbles;Nap at five|teddy,balloons,cupcake|i:playful,natural
        Birthday Collage|A year of you|Best of you|Twelve months, a thousand photos, these ones.|To many more|+1|Laughs;Trips;Haircuts|girl,balloons,beach,cake|f:playful,retro
        Pool Party|Bring a towel|Pool party|Cannonballs from two o'clock.|Dive in|SAT 2 PM|Towels;Floats;Ice cream|beach,icecream,glasses|e:summer,playful
        """),
        ("Holidays", "playful,elegant,bold", """
        Merry Christmas|From all of us|Merry Christmas|Warm rooms, full plates and long naps.|With love|24 DEC|Warm rooms;Full plates;Long naps|tree,bauble,gift|n:xmas
        Christmas Sale|Before the 24th|The gift sale|Something for everyone, even your uncle.|Find gifts|30% off|Under $20;Under $50;For everyone|gift,bauble,tree|s:xmas
        Christmas Market|Lights on at five|Christmas market|Mulled wine, warm chestnuts, cold noses.|See you there|28 NOV|Mulled wine;Chestnuts;Carols|snow,tree,lantern|e:xmas
        Christmas Dinner|You're invited|Christmas dinner|Bring an appetite and one bad jumper.|Reply by Sunday|24 December, 6 PM||bauble,snow,candle|i:xmas
        New Year's Eve|Last night of the year|Happy new year|New page, same good people.|Cheers|31 DEC|Ten;Nine;Eight|fireworks,stars,night|e:newyear
        New Year Goals|A fresh start|Small goals for a big year|One of them is allowed to be a nap.|Save this|3 goals|Walk more;Worry less;Call grandma|fireworks,stars,book|l:newyear
        Halloween Party|If you dare|Halloween party|Come as you aren't.|Enter|31 OCT|Costumes;Candy;Bad jokes|pumpkin,night,stars|e:halloween
        Spooky Sale|Boo|Scary good prices|Look away if you like full price.|Trick or treat|-31%|Costumes;Candy;Candles|pumpkin,candle,tote|s:halloween
        Valentine's Day|For you|Be mine|Roses are red, this card is too.|With love|♥|Flowers;Chocolate;Time|bouquet,petals,gift|i:valentine
        Valentine Dinner|Table for two|Dinner for two|Candles are lit from six.|Book a table|14 FEB|Three courses;Two glasses;One candle|table,drapes,candle|e:valentine
        Galentine|For the girls|Love your friends|They've seen your worst haircut.|Tag them|13 FEB|Brunch;Laughs;No boys|girl,woman,cupcake|q:valentine
        Easter Greetings|Hop hop|Happy Easter|May you find all the good ones.|Happy hunting|Easter|Eggs;Sun;Chocolate|egg,meadow,bouquet|n:easter
        Easter Brunch|Sunday at eleven|Easter brunch|Eggs in every form.|Join us|11 AM|Eggs;Lamb;Carrot cake|egg,table,bread|e:easter
        Eid Mubarak|Blessed days|Eid Mubarak|Peace, sweets and family around you.|From our family|Eid|Peace;Sweets;Family|lantern,stars,night|n:eid
        Ramadan Hours|This month|Ramadan kareem|We close early and open again after sunset.|||Weekdays = 10 to 5;After sunset = 8 to 11;Friday = 2 to 5|lantern,night|h:eid
        Lunar New Year|A lucky year|Lunar new year|Red envelopes, long noodles, loud evenings.|Good fortune|Good luck|Luck;Health;Long noodles|lantern,fireworks,petals|n:lunar
        Diwali Lights|Festival of lights|Happy Diwali|May your home be bright and your plate be full.|Shine on|Diwali|Light;Sweets;Family|diya,fireworks,lantern|n:diwali
        Diwali Offer|Bright deals|Diwali offers|Light up the house for less.|Shop lights|20% off|Lamps;Sweets;Gifts|diya,lantern,gift|s:diwali
        Mother's Day|Thank you, mum|For the best mum|Who always knew where everything was.|Call her|Sunday|Flowers;Breakfast;A long hug|bouquet,petals,vase|i:valentine,natural
        Father's Day|Thanks, dad|Best dad around|Still laughing at his own jokes.|Tell him|Sunday|Coffee;Tools;Bad jokes|mug,man,watch|n:autumn,retro
        St Patrick's|Wear green|Lucky you|Green shirts, loud songs, good stew.|Join in|17 MAR|Music;Stew;Dancing|juice,hat,meadow|e:stpat
        Thanksgiving|So much to be thankful for|Happy thanksgiving|For full tables and the people around them.|With thanks|Thank you|Turkey;Pie;Leftovers|bread,table,candle|n:autumn
        Autumn Days|Hello, October|Autumn is here|Boots, soup and golden walks.|Cosy up|October|Boots;Soup;Candles|forest,pumpkin,mug|q:autumn
        First of Summer|Longest day|Hello, summer|Shoes off, windows open.|Go outside|21 JUN|Swim;Nap;Repeat|beach,icecream,glasses|n:summer
        Winter Greetings|Warm wishes|Season's greetings|Wrap up warm and take it easy.|From us to you|Winter|Tea;Blankets;Early nights|snow,snowman,cap|n:winter
        Black Friday|One day|Black Friday|The big one. No tricks, no small print.|Start early|-70%|From midnight;Online first;All stores|tote,headphones,sneaker|s:bold,tech
        """),
        ("Quotes", "elegant,bold,natural,playful,retro", """
        Start Small|Today|Start small. Start badly. But start.|Your Name||||mountains,sky|q
        Rest Counts|A note to self|Rest is part of the work.|Your Name||||lake,clouds|q:natural,elegant
        Kind Words|Remember|Be soft with yourself. You're new at today.|Your Name||||petals,meadow|q:playful,elegant
        Make Things|Monday|Make the thing you wish existed.|Your Name||||desk,bulb|q:bold,retro
        Slow Growth|Patience|Trees don't rush, and look at them.|Your Name||||forest,plant|q:natural
        Brave Enough|Go on|Be a beginner. It suits you.|Your Name||||road,sky|q:bold,playful
        Quiet Power|Listen|The quiet ones are building something.|Your Name||||night,mountains|q:elegant,tech
        Good Coffee|Good morning|First coffee, then courage.|Your Name||||mug,cup,table|q:retro,playful
        Own Pace|No hurry|Your pace is a pace.|Your Name||||desert,road|q:natural,bold
        Less Noise|Simple|Less, but on purpose.|Your Name||||lake,drapes|q:clean,elegant
        Good Things|Soon|Good things are already looking for you.|Your Name||||stars,meadow|q:playful,elegant
        Keep Going|Halfway|You didn't come this far to only come this far.|Your Name||||mountains,road|q:bold,retro
        Friday Feeling|Finally|It's Friday. Act surprised.|Your Name||||beach,juice|q:playful,retro
        """),
        ("Social", "playful,bold,retro,tech", """
        This or That|Pick one|This or that?|Share your picks.|||Coffee / Tea;Beach / Mountains;Early / Late;Cats / Dogs;Call / Text||o
        Food Fight|Be honest|This or that: food|Tag a hungry friend.|||Sweet / Salty;Pizza / Pasta;Crunchy / Soft;Breakfast / Dinner;Ketchup / Mayo||o:playful,retro
        Travel Picks|Choose|Travel edition|Share your picks.|||Window / Aisle;Plan / Wing it;Hotel / Tent;City / Sea;Photos / Memories||o:natural,playful
        Weekend Poll|Vote|What's the plan this weekend?|Vote below.|||Doing nothing;Going out;Cleaning, sadly;All of it||v
        Next Colour|You decide|Which colour comes next?|The winner goes into production.|||Forest green;Butter yellow;Sky blue||v:clean,playful
        Hot Take|Agree or not?|Pineapple belongs on pizza|Fight in the comments.|||Agree;Absolutely not||v:bold,retro
        Group Chat|Every single time|Planning dinner|Tag the group.|||Dinner on Friday?;Yes! Where?;Anywhere is fine;Tacos?;Anywhere but tacos;...||c
        Shop Chat|Real messages|You ask, we answer|Write to us any time.|||Hi, is this back in stock?;It is! Since this morning;In green as well?;Green too;I'll take two||c:clean,playful
        Mum Texts|Classic|Texting mum|She means well.|||Did you eat?;Yes, mum;What did you eat?;Pasta;With vegetables?;...pasta||c:retro,playful
        About Me|Hello|Five things about me|Now you.|Follow along|Hi|I collect maps;I burn toast;I never finish tea;I love trains;I'm always early|girl,boy,woman|l:playful,retro
        Photo Dump|Lately|Photo dump|A few good ones from this month.|See more|July|Sun;Friends;Leftovers|beach,girl,street,icecream|f:retro,playful
        Ask Me|Ask away|Ask me anything|Nothing too serious, please.|Type below|?|Work;Life;Sandwiches|girl,mic,phone|n:playful,bold
        Grocery List|Sunday shop|GROCERIES|Bring a bag. You will forget.||23.40|Tomatoes = 3.20;Bread = 4.00;Good butter = 5.50;Peaches = 4.70;Flowers, just because = 6.00||z:retro,natural
        Month Recap|My month|RECEIPT|Thank you, come again.||a lot|Coffees = 41;Naps = 9;Trains missed = 3;Good ideas = 2;Regrets = 0||z:playful,bold
        """),
        ("Tips", "clean,bold,playful,natural", """
        Better Photos|Phone photography|Five photo tips|No new camera needed.|Save this|5 tips|Clean the lens;Find a window;Step closer;Lower the phone;Take ten more|camera,phone,lake|l
        Save Money|Money|Spend less without pain|Start with the boring stuff.|Save this|4 habits|Cook once, eat twice;Cancel one thing;Wait a day;Walk there|jar,chart,key|l:clean,bold
        Small Business|For shop owners|Win your first ten customers|No budget, some courage.|Follow for more|10|Tell your friends;Show the work;Answer fast;Ask for reviews;Say thank you|megaphone,tote,chart|l:bold,clean
        Desk Stretch|Every hour|Stretch at your desk|Two minutes, no gym clothes.|Do it now|2 min|Roll your shoulders;Look far away;Stand up;Shake it out|chair,mat,laptop|l:playful,natural
        Meal Prep|Sunday|Cook once, eat all week|Three pans and one podcast.|Save the plan|1 hour|Roast vegetables;Boil grains;Make a sauce;Pack five boxes|bowl,kitchen,bread|l:natural,retro
        Focus|Deep work|How to focus again|It's not you. It's the notifications.|Try it today|25 min|Phone in another room;One tab;25 minutes;Real break|laptop,headphones,lamp|l:tech,clean
        Selling Tip|Tip of the day|Show it in someone's hands|Products look better when they look used.|Follow for more|Tip 3|Show scale;Show use;Show care|bag,phone,woman|p:bold,playful
        Myth Busted|Myth or fact|You don't need ten steps|Three good ones are enough.|Share this|Myth|Wash;Cream;Sunscreen|jar,bottle,soap|n:clean,playful
        Laundry Hacks|Clothes last longer|Wash it colder|Four habits your jumpers will love.|Save this|30°|Inside out;Cold water;Less soap;Dry flat|shirt,soap,cap|l:clean,natural
        Plant Hacks|Green tips|Water less|Most plants drown.|Save this|1 finger|Finger in the soil;Dry? Water;Wet? Wait|plant,vase,room|l:natural,playful
        Career Tips|Interview|Before the interview|Read this on the train.|Good luck|5 min early|Know three facts;Prepare two questions;Arrive early;Breathe|man,desk,watch|l:clean,elegant
        """),
        ("Carousel", "bold,clean,playful,natural,tech", """
        Swipe Tips|Swipe|Four habits of calm people|None of them is a morning ice bath.|Save this|4|Write it down;Say no once a day;Leave ten minutes early;Go to bed|plant,mug|k
        Product Story|New in|Meet your new favourite|Swipe to see what makes it good.|Link in bio|$39|Real leather;Fits a laptop;Repaired for free|bag,backpack|k:elegant,natural
        Three Mistakes|Stop doing this|Three pricing mistakes|And what to do about them.|Follow for more|3|Guessing: Ask five customers instead.;Copying: Your costs are not their costs.;Waiting: Raise it a little, every year.|chart,megaphone|k:bold,clean
        Travel Story|Three days|A weekend in the hills|One bag, two trains, no plan.|Save the route|3 days|Friday: train and soup;Saturday: up;Sunday: slowly down|mountains,forest,lake|k:natural,retro
        Recipe Steps|Swipe to cook|Bread without kneading|Mix it tonight, bake it tomorrow.|Save the recipe|4 steps|Mix flour, water, salt, yeast;Wait twelve hours;Fold it once;Bake it hot|bread,kitchen|k:retro,natural
        Course Teaser|Free lesson|Learn to edit a photo|Three slides, one skill.|Start free|1 skill|Light first: Bring up the shadows a little.;Then colour: Warm it until it feels right.;Then stop: Undo the last thing you did.|camera,laptop|k:tech,clean
        New Menu Slides|Fresh today|The spring menu|Three new plates and one old friend.|Book a table|New|Pea soup;Lemon chicken;Rhubarb tart;The burger, of course|bowl,burger|k:playful,natural
        Fit Plan Slides|Ten minutes|A tiny full body workout|Do it before the kettle boils twice.|Save it|10 min|20 squats;10 push-ups;30 second plank;Repeat three times|kettlebell,dumbbell|k:bold,tech
        Shop Tour|Come in|A little shop tour|Three corners we like best.|Visit us|Open daily|The window;The long table;The secret shelf|street,room,vase|k:playful,retro
        Before You Buy|Read first|Before you buy a sofa|Four questions that save a return.|Save this|4|Will it fit the door?;Who sits on it?;Can you wash it?;Have you napped on it?|sofa,chair|k:clean,retro
        Brand Story|Our story|How it started|With one oven and a bad idea.|Read more|2019|One oven: In a kitchen of four square metres.;One stall: Rain, wind and six customers.;One shop: Come and see it.|cake,cup|k:elegant,playful
        """),
        ("Thumbnails", "bold,tech,retro,playful", """
        Video Tips|Watch this first|5 tips you need|||5|Before;After|girl,laptop|t
        Video Challenge|Day one|I tried it for 30 days|Part 1||30|Day 1;Day 30|boy,dumbbell|t
        Video Review|Honest review|Is it worth it?|After six months||7/10|Old;New|man,phone,headphones|t:tech,bold
        Video Recipe|Dinner in 10|The easiest pasta ever|One pan||10|Shop;Homemade|bowl,table,pizza|t:playful,retro
        Video Travel|We got lost|3 days, no map|Full story||72h|Plan;Reality|suitcase,mountains,desert|t:bold,retro
        Video Tutorial|Beginner guide|Start here|No skills needed||101|Amateur;Pro|woman,desk,laptop|t:clean,bold
        Video Gaming|Final round|This was close|Watch to the end||1 HP|Me;Them|gamepad,headphones|t:tech,bold
        Video Money|My numbers|How I saved 1,000|In one month||1K|Before;After|man,chart,key|t:bold,clean
        Video Room|Extreme makeover|New room in 24 hours|On a budget||24|Before;After|chair,room,lamp|t:playful,retro
        Video Car|First drive|Don't buy it yet|What they don't say||0-100|Petrol;Electric|car,road|t:bold,tech
        Video Podcast|Episode 24|He changed my mind|Full talk||24|Then;Now|mic,man,woman|t:tech,clean
        """),
    ]
}
