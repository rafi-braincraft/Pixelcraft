/// What the templates say. One line is one text, which becomes three designs:
/// name | kicker | title | text | button | big words | points; points | pictures | kind : moods
///
/// The kinds are explained at `Layouts.pools`. In lists, `=` parts a name from its price or a time from its name, `/` parts two choices and `:` a heading from its text.
nonisolated extension Briefs {
    static let shop: [(String, String, String)] = [
        ("Sale", "bold,retro,playful,clean", """
        Weekend Sale|This weekend only|The big weekend sale|Everything you love for less, Friday to Sunday.|Shop now|40% off|Friday;Saturday;Sunday|tote,sneaker,bag|s
        Flash Hours|Ends at midnight|Flash sale|Six hours, hundreds of pieces, one small price.|Be quick|-50%|One day;No code;While stock lasts|watch,sneaker,headphones|s:bold,tech
        End of Season|Last chance|Season finale|Make room for something new. Last sizes go first.|Grab yours|60% off|Coats;Knits;Boots|heel,dress,bag|s:elegant,bold
        Two for One|Better together|Buy one, get one|Pick any two and pay for one. Mix them as you like.|Pick your pair|2 for 1|Any size;Any colour;In store too|jar,bottle,soap|s:playful,clean
        Members Only|A thank you|Your private sale|Early access for the people on our list.|Log in to shop|30% off|Early access;Free delivery;Extra gifts|perfume,bag,watch|s:luxe,elegant
        Coupon Day|Cut me out|Take ten off|On your next order over fifty.|Code: TENOFF|$10 off||tote,gift,mug|s:retro,playful
        Clearance|Everything must go|Final clearance|Hundreds of last pieces from three dollars.|Come early|from $3|Shoes;Homeware;Toys|lamp,sneaker,teddy|s:bold,retro
        Payday Treat|You earned it|Payday treats|Something small for you, a little off from us.|Treat yourself|25% off|Beauty;Bags;Books|lipstick,bag,book|s:playful,elegant
        Midweek Deal|Every Wednesday|Midweek madness|A new deal every week, gone by Thursday.|See today's deal|-35%|New each week;Limited stock;No code|headphones,cap,speaker|s:bold,tech,clean
        Bundle Price|Save more|Better in a bundle|Three favourites in one box for one good price.|Build your box|3 for $29|Pick three;Free gift box;Ships in a day|candle,soap,jar|s:natural,clean
        Student Days|With student card|Student discount|All year round, on everything, in store and online.|Show your card|15% off|All year;In store;Online|backpack,laptop,book|s:bold,playful
        """),
        ("New Arrival", "clean,elegant,bold,natural", """
        Just Landed|New in|Just landed|Fresh from the workshop and ready for you.|See what's new|New|Light;Strong;Made to last|sneaker,cap,backpack|p
        First Look|Coming soon|A first look|Something we have been working on all year.|Join the list|12 May|Sign up;Get early access;Be first|perfume,bottle,jar|p:luxe,elegant
        Spring Drop|The spring drop|New season, new colours|Twelve pieces in the colours of the first warm days.|Explore|12 pieces|Linen;Cotton;Canvas|dress,bag,glasses|f:playful,natural
        Launch Day|It's here|Launch day|After two years of work, it is finally yours.|Order today|from $49|Two years of work;Four colours;Free returns|speaker,headphones,phone|p:tech,bold
        Limited Run|Only 200 made|Limited edition|Numbered by hand. When they are gone, they are gone.|Get yours|1 of 200|Numbered;Signed;Boxed|watch,perfume,book|p:luxe,elegant
        Back Again|You asked|Back in stock|The one everybody wrote to us about has returned.|Order now|It's back|More sizes;Same price;Ships today|mug,candle,vase|p:playful,natural
        New Colour|One more shade|Now in green|The classic you know, in a colour you don't.|See the colour|+1|Same shape;Same fabric;New shade|bag,cap,chair|p:natural,clean
        Pre Order|Be the first|Pre-order open|Reserve yours today. We ship on the first of the month.|Reserve now|1 June|Pay later;Cancel anytime;First to ship|camera,watch,gamepad|p:tech,clean
        Small Batch|Batch no. 7|A new small batch|Poured on Monday, packed by Friday.|Shop the batch|No. 7|Natural wax;Cotton wick;40 hours|candle,jar,soap|p:natural,elegant
        The Edit|This month|The new edit|Our favourite pieces for the weeks ahead.|View the edit|No. 4|Soft knits;Easy trousers;Good shoes|woman,dress,heel|f:elegant,clean
        Second Edition|Even better|Version two|Lighter, quieter and a little more you.|Learn more|2.0|20% lighter;Twice the battery;Softer grip|headphones,speaker,mic|p:tech,bold
        """),
        ("Product", "clean,natural,elegant,bold", """
        Four Good Reasons|Why you'll love it|Made to be used|Simple things, made well.|Shop now|$38|No plastic;Refills for life;Gentle on skin;Made nearby|bottle,jar,spray|p
        Inside the Bag|Look closer|Room for all of it|A pocket for everything you carry.|See inside|$120|Laptop sleeve;Hidden pocket;Rain cover;Padded straps|backpack,bag,suitcase|p
        Soft on Skin|Everyday care|Soft on skin|Three ingredients you can pronounce, and nothing else.|Try it|$14|Oat;Honey;Olive oil|soap,jar,bottle|p:natural,elegant
        Desk Upgrade|Work happier|A better desk day|Small things that make long days shorter.|Set up your desk|from $25|Warm light;Less noise;More space|lamp,headphones,mug|p:clean,tech
        Key Facts|The details|Everything it does|Good to know before you decide.|Read more|48 h|48 h battery;Water resistant;Two year warranty;Free returns|watch,speaker,headphones|p:tech,clean
        How to Use|Three easy steps|How to use it|Once in the morning, once at night.|Watch the video|3 steps|Shake it well;Spray once;Let it dry|spray,perfume,bottle|l:clean,natural
        Best Seller|Number one|Our best seller|The one people come back for.|Get yours|$24|Over a thousand sold;Refill or gift;Ships tomorrow|candle,mug,jar|p:bold,playful
        Gift Idea|For someone nice|The easy gift|Wrapped, ribboned and ready to give.|Send a gift|$35|Free wrapping;Handwritten card;Sent for you|gift,candle,perfume|p:playful,elegant
        Size Guide|Find your fit|Which one is yours?|Small for the table, large for the floor.|Compare sizes|S M L|Small;Medium;Large|vase,lamp,plant|p:clean,natural
        Quality Promise|Our promise|Good for ten years|If it breaks, we fix it. That simple.|Our promise|10 years|Solid wood;Spare parts;Free repairs|chair,lamp,sofa|p:natural,clean
        Made to Match|Goes together|A matching set|One look for the whole shelf.|Shop the set|$59|Bottle;Jar;Soap|bottle,jar,soap|p:elegant,playful
        """),
        ("Fashion", "elegant,clean,bold,retro", """
        New Collection|Spring and summer|The new collection|Easy shapes in linen and cotton.|Discover|24 looks|Linen;Cotton;Silk|woman,dress,man|f
        Street Style|On the street|City layers|Big coats, soft knits and good shoes.|Shop the look|No. 12|Big coats;Soft knits;Good shoes|man,street,sneaker|f:bold,retro
        Capsule|Ten pieces|A small wardrobe|Everything goes with everything.|Build yours|10 pieces|Two trousers;Three shirts;One good coat|shirt,dress,heel|p:clean,natural
        Denim Days|Blue again|Denim days|Washed, worn and wonderful.|Find your pair|from $69|Straight;Wide;Cropped|girl,street,shirt|f:retro,bold
        Evening|After eight|Dressed for tonight|Black, gold and a little shine.|See the evening edit|New|Silk;Velvet;Satin|heel,dress,ring|p:luxe,elegant
        Lookbook|Lookbook|VOLUME|A quiet season in ten pictures.|Turn the page|Issue 4|Soft tailoring;Warm colours;Long lines|woman,man,girl|f:elegant,clean
        Sneaker Drop|Friday, ten sharp|The Friday drop|One colour, one day, one pair each.|Set a reminder|10 AM|One pair each;Online only;No restock|sneaker,cap,backpack|p:bold,tech
        Knit Season|Stay warm|Knitwear is back|Soft wool for cold mornings.|Feel it|from $55|Merino;Alpaca;Cotton|boy,woman,cap|f:natural,elegant
        Style Tip|Try this|One shirt, three ways|Tucked, tied or open over a tee.|Save this|1 = 3|Tucked in;Tied at the waist;Open over a tee|shirt,girl,man|l:clean,playful
        Sunglasses|For bright days|Made for the sun|New frames in five warm shades.|Try them on|$45|Full protection;Light frames;Five shades|glasses,beach,girl|p:playful,retro
        Second Life|Pre-loved|A second life|Good clothes deserve another round.|Shop pre-loved|from $9|Checked;Washed;Loved again|dress,heel,bag|p:natural,retro
        """),
        ("Beauty", "elegant,playful,luxe,natural", """
        Glow Up|Daily glow|Your skin, but rested|A light serum for tired mornings.|Get the glow|$32|Vitamin C;Aloe;Rose water|bottle,jar,woman|p
        Lip Colour|Eight new shades|Colour that stays|From coffee to dinner without a mirror.|Find your shade|$18|Coral;Berry;Rosewood|lipstick,perfume,girl|p:playful,luxe
        Morning Routine|Five minutes|A morning routine|Slow down before the day speeds up.|Save this|5 min|Wash;Tone;Serum;Cream;Sunscreen|soap,bottle,jar|l:natural,clean
        Salon Day|Open Tuesday to Saturday|Time for new hair|Cut, colour and a good coffee.|Book a chair|-20%|Cut;Colour;Care|woman,girl,man|f:elegant,bold
        Nail Studio|Fresh nails|Nails like candy|Short, long, round or square.|Book now|from $25|Gel;Shape;Polish|petals,girl,drapes|f:playful,luxe
        Scent Story|Eau de parfum|A walk after rain|Fig, cedar and wet leaves.|Smell the story|50 ml|Fig;Cedar;Amber|perfume,candle,bouquet|p:luxe,elegant
        Mask Night|Sunday evening|Mask on, phone off|Fifteen minutes that belong to you.|Take a break|15 min|Clay;Honey;Quiet|jar,candle,woman|p:natural,playful
        Clean Beauty|Nothing to hide|Short list, soft skin|Six ingredients on the front of the pack.|Read the label|6|No perfume;No colour;No secrets|soap,jar,spray|p:natural,clean
        Gift Set|Ready to give|The little luxury box|Three minis in a box too nice to throw away.|Gift it|$48|Cleanser;Serum;Cream|gift,perfume,lipstick|p:luxe,playful
        Brow Bar|Walk in|Brows in ten minutes|Shape and tint while you wait.|Walk in today|$15|Shape;Tint;Done|woman,girl,petals|f:elegant,clean
        Self Care|A reminder|Be kind to your skin|And to the person wearing it.|Take care|♥|Drink water;Sleep;Moisturise|petals,candle,bottle|p:playful,natural
        """),
        ("Jewellery", "luxe,elegant,clean", """
        Fine Gold|Fine jewellery|Quiet gold|Thin, warm and made to be worn every day.|Discover|18 k|Recycled gold;Handmade;Made to order|ring,watch,woman|p
        The Ring|One question|She said yes|Rings for the big question and every day after.|See the rings|from $390|Ethical stones;Free sizing;Lifetime care|ring,drapes,bouquet|p
        Pearl Season|New pearls|Not your granny's pearls|Uneven, bright and a little wild.|Shop pearls|$75|Freshwater;Silver;One of a kind|girl,woman,ring|f:elegant,playful
        Time Piece|Since this morning|Take your time|A small watch with a big face.|See the watch|$180|Steel case;Leather strap;Ten year battery|watch,man,ring|p:luxe,clean
        Charm Bar|Make it yours|Build your bracelet|Pick a chain, add a story.|Start building|from $20|Letters;Stars;Birthstones|ring,girl,gift|p:playful,elegant
        Engraving|Free this month|Words worth keeping|A name, a date or a small secret.|Add yours|Free|Names;Dates;Places|watch,ring,book|p:elegant,luxe
        Stack Them|Mix metals|Stack them high|Silver next to gold is allowed now.|Mix and match|3 for $90|Silver;Gold;Rose|ring,woman,watch|p:clean,elegant
        Silver Sale|A rare thing|Silver week|Seven days of silver for less.|Shop silver|-25%|Rings;Chains;Earrings|ring,watch,perfume|s:elegant,luxe
        Studio Visit|By appointment|Visit the studio|See how it is made and try everything on.|Book a visit|1:1|Tea;Time;No pressure|man,woman,drapes|f:luxe,elegant
        Care Tips|Keep it bright|Look after your gold|Three small habits that keep it shining.|Save this|3 tips|Take it off to swim;Store it dry;Polish with a soft cloth|ring,watch,candle|l:clean,elegant
        Anniversary|Still yes|Ten years of yes|Mark the big ones with something small.|Find a gift|10 years|Boxed;Engraved;Sent with a note|ring,gift,bouquet|p:luxe,elegant
        """),
        ("Handmade", "natural,retro,playful,elegant", """
        Made by Hand|Slow made|Made by two hands|Every piece is a little different. That's the point.|Visit the shop|No two alike|Clay;Glaze;Patience|vase,mug,plant|p
        Market Day|Find us on Saturday|See you at the market|Come early, bring a bag and say hello.|Get directions|9 to 2|Ceramics;Prints;Plants|market,tote,mug|f:retro,natural
        Behind the Craft|In the studio|How it's made|From a lump of clay to your morning coffee.|See the process|14 days|Shape it;Dry it;Glaze it;Fire it|vase,mug,man|l:natural,elegant
        Custom Order|Just for you|Make it yours|Your colours, your size, your name on the bottom.|Start an order|2 weeks|Pick a shape;Pick a glaze;Wait two weeks|mug,vase,gift|p:playful,natural
        Shop Small|Thank you|You bought from a person|A real one, who did a small dance.|Shop small|♥|No middlemen;No rush;No waste|tote,candle,soap|n:playful,retro
        Workshop|Saturday class|Learn to throw a pot|Two hours, one wheel, very messy hands.|Save a spot|$45|Clay included;Tea included;Bring an apron|girl,vase,woman|f:natural,retro
        Print Shop|New prints|Something for that wall|Six small prints on thick, soft paper.|See the prints|A4|Thick paper;Four inks;Signed|room,book,tote|f:retro,clean
        Knitted|One stitch at a time|Knitted slowly|A scarf takes nine hours and two films.|Order a scarf|9 hours|Wool;Time;Good films|woman,cap,boy|f:natural,playful
        Studio Sale|Seconds and samples|Slightly wonky sale|Small mistakes, small prices, big charm.|Come and look|-40%|Seconds;Samples;Last ones|vase,mug,candle|s:retro,playful
        Natural Dyes|From the garden|Coloured by plants|Onion, walnut and a lot of patience.|Read the story|100%|Onion;Walnut;Indigo|petals,shirt,tote|p:natural,elegant
        Gift Wrap|Free until Sunday|Wrapped for you|Brown paper, cotton string and a sprig of green.|Add wrapping|Free|Brown paper;Cotton string;A small note|gift,candle,bouquet|p:natural,elegant
        """),
    ]
}
