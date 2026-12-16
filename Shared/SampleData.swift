import Foundation

/// Built-in stories so the UI works before networking or an API key is set up.
/// Tech's are based on real stories; the other topics' are made-up examples (source "Sample").
nonisolated enum SampleData {
    /// All sample stories are dated the day the brief is made, so they show as "Today".
    static func brief(_ topic: SkimTopic = .tech, for date: Date = Date()) -> Brief {
        let today = Brief.shortDate(date)
        let (stories, term) = content(for: topic)
        let dated = stories.map { story in
            var story = story
            story.date = today
            return story
        }
        return Brief(topic: topic, day: DayKey.string(for: date), generatedAt: date, kind: .sample,
                     stories: dated, term: term)
    }

    private static func content(for topic: SkimTopic) -> ([Story], Term) {
        switch topic {
        case .tech: (stories, term)
        case .finance: (financeStories, financeTerm)
        case .stocks: (stocksStories, stocksTerm)
        case .politics: (politicsStories, politicsTerm)
        }
    }

    /// A made-up sample story. The link points at example.com, so it's clearly not a real article.
    private static func sample(_ topic: SkimTopic, _ number: Int, category: String, title: String,
                               summary: String, simple: String, isBig: Bool = false, highlight: String,
                               widgetSummary: String, widgetShort: String) -> Story {
        Story(category: category, title: title, summary: summary, simple: simple, source: "Sample",
              url: "https://example.com/skim-sample/\(topic.rawValue)-\(number)", date: "",
              isBig: isBig, highlight: highlight, widgetSummary: widgetSummary, widgetShort: widgetShort)
    }

    static let term = Term(
        word: "Supply chain attack",
        definition: "Hacking one shared supplier to reach every company that uses it.",
        storyId: "https://www.techmeme.com",
        example: "It's like poisoning one flour mill to reach every bakery that buys its flour."
    )

    static let stories: [Story] = [
        Story(
            category: "AI",
            title: "OpenAI ships two new models built for work",
            summary: "OpenAI released **two new models, GPT-6.2 Astra and Sol**, built for professional work. They're designed for complex, multi-step tasks while **using less computing power** than earlier models.",
            simple: "OpenAI made two new AI helpers meant for office jobs, like planning a project or crunching a report. Think of a new car that goes further on **less fuel**: they do bigger jobs while using less computer power.",
            source: "The Neuron",
            url: "https://www.theneurondaily.com",
            date: "Nov 18",
            isBig: false,
            highlight: "using less computing power",
            widgetSummary: "OpenAI's two new work models handle complex tasks while using less computing power.",
            widgetShort: "New OpenAI models do complex work using less computing power."
        ),
        Story(
            category: "Robotics",
            title: "Robots that learn by watching people",
            summary: "Nvidia's **GR00T 2** teaches robots by **showing them videos of people** doing a task. In Nvidia's tests, a two-handed robot went **from 40% to 95%** success after five demos per task.",
            simple: "Instead of programming every move, you show the robot a video of a person doing the job, the way you'd learn a recipe from a cooking video. After **five examples**, the robot got it right almost **every time**.",
            source: "TechEnclave",
            url: "https://techenclave.com",
            date: "Nov 10",
            isBig: false,
            highlight: "from 40% to 95%",
            widgetSummary: "Robots learned from videos of people, going from 40% to 95% success after five demos.",
            widgetShort: "Robots learning from videos went from 40% to 95% success."
        ),
        Story(
            category: "Apple",
            title: "Siri opens up to app developers",
            summary: "In the **iOS 27.3 beta**, developers can add **custom actions and multi-step skills** to Siri. App Store submissions for these skills open **in the spring**.",
            simple: "Siri can soon learn new tricks from the apps on your phone, like a universal remote that suddenly works with every device. You could ask Siri to **do several steps inside an app** in one go, starting **next spring**.",
            source: "TechEnclave",
            url: "https://techenclave.com/c/apple",
            date: "Nov 3",
            isBig: false,
            highlight: "custom actions and multi-step skills",
            widgetSummary: "Apps can give Siri custom actions and multi-step skills, with App Store submissions in spring.",
            widgetShort: "Apps can now give Siri custom actions and multi-step skills."
        ),
        Story(
            category: "Security",
            title: "One shared tool, 178 hacked websites",
            summary: "Malicious code reached **178 organisations'** websites through **Optimizely**, a widely used testing tool. It's a classic **supply chain attack**: hack one supplier, reach all its customers.",
            simple: "Lots of websites use the same helper tool. Attackers broke into that one tool, so the bad code spread to **178 sites at once**, like a contaminated ingredient ending up in every restaurant that buys from the **same supplier**.",
            source: "Techmeme",
            url: "https://www.techmeme.com",
            date: "Nov 16",
            isBig: false,
            highlight: "178 organisations' websites",
            widgetSummary: "One hacked testing tool, Optimizely, spread malicious code to 178 organisations' websites.",
            widgetShort: "One hacked tool spread bad code to 178 organisations' websites."
        ),
        Story(
            category: "Big Tech",
            title: "ChatGPT is catching up to Google search",
            summary: "OpenAI says ChatGPT now handles about **one-fifth as many searches as Google**. Publishers argue that AI answers **replace visits to their articles**, cutting the traffic they rely on.",
            simple: "For every five questions people type into Google, ChatGPT now gets about **one**. News sites worry because if the AI gives you the answer, you **never click through** to read their article, like reading the back cover and skipping the book.",
            source: "MarketingProfs",
            url: "https://www.marketingprofs.com",
            date: "Nov 6",
            isBig: true,
            highlight: "one-fifth as many searches as Google",
            widgetSummary: "ChatGPT now handles about one-fifth as many searches as Google, and publishers are worried.",
            widgetShort: "ChatGPT now gets one-fifth as many searches as Google."
        ),
    ]

    // MARK: - Finance

    static let financeTerm = Term(
        word: "Policy rate",
        definition: "The interest rate a central bank sets to steer borrowing costs.",
        storyId: "https://example.com/skim-sample/finance-2",
        example: "It works like a thermostat: turning it up cools spending, turning it down warms it."
    )

    static let financeStories: [Story] = [
        sample(.finance, 1, category: "Economy", title: "Inflation cools for a third month",
               summary: "Consumer prices rose **2.1% over the past year**, down from 2.4% the month before. Lower **gas and grocery prices** did most of the work.",
               simple: "Prices are still going up, but more slowly, like a car easing off the gas. Cheaper **fuel and food** were the main reasons.",
               isBig: true, highlight: "2.1% over the past year",
               widgetSummary: "Consumer prices rose 2.1% over the past year, the third month of slower growth.",
               widgetShort: "Consumer prices rose 2.1% over the past year."),
        sample(.finance, 2, category: "Banking", title: "Central bank holds its key rate steady",
               summary: "The central bank kept its **policy rate at 2.75%** and said it will watch whether inflation keeps falling. It was the **second hold in a row**.",
               simple: "The bank left the price of borrowing unchanged, like a landlord deciding not to raise the rent this year. Loan and mortgage rates should **stay about the same** for now.",
               highlight: "policy rate at 2.75%",
               widgetSummary: "The central bank kept its policy rate at 2.75% and will watch inflation before moving.",
               widgetShort: "The central bank kept its policy rate at 2.75%."),
        sample(.finance, 3, category: "Jobs", title: "Hiring slows but unemployment holds",
               summary: "Employers added **fewer jobs than expected** last month, while the **unemployment rate stayed at 6.5%**. Wage growth also eased slightly.",
               simple: "Companies hired fewer people than forecast, but about as many people are looking for work as before, like a busy restaurant seating guests a bit more slowly.",
               highlight: "unemployment rate stayed at 6.5%",
               widgetSummary: "Hiring slowed last month, but the unemployment rate stayed at 6.5%.",
               widgetShort: "Hiring slowed, but the unemployment rate stayed at 6.5%."),
        sample(.finance, 4, category: "Housing", title: "Home sales pick up as mortgage rates dip",
               summary: "Home sales rose **8% from a year earlier** as average mortgage rates fell. Prices were **mostly flat**, so buyers had more room to negotiate.",
               simple: "Cheaper loans brought more buyers back, like a sale bringing shoppers into a store. Prices didn't jump, so buyers could **bargain a little**.",
               highlight: "8% from a year earlier",
               widgetSummary: "Home sales rose 8% from a year earlier as mortgage rates dipped.",
               widgetShort: "Home sales rose 8% from a year earlier."),
        sample(.finance, 5, category: "Trade", title: "New tariff raises costs for small importers",
               summary: "A new **10% tariff on imported steel** took effect this week. Small manufacturers say it **raises their costs**, while supporters say it protects domestic mills.",
               simple: "A tariff is a tax on goods from abroad, like a cover charge at the border. Small factories that buy steel say they'll **pay more**; supporters say local mills will sell more.",
               highlight: "10% tariff on imported steel",
               widgetSummary: "A new 10% tariff on imported steel raises costs for small manufacturers.",
               widgetShort: "A new 10% tariff on imported steel took effect this week."),
    ]

    // MARK: - Stocks (news only: no prices to act on, no advice)

    static let stocksTerm = Term(
        word: "Stock split",
        definition: "Splitting each share into several cheaper ones, same total value.",
        storyId: "https://example.com/skim-sample/stocks-5",
        example: "Like swapping a $10 bill for ten $1 bills: more pieces, same money."
    )

    static let stocksStories: [Story] = [
        sample(.stocks, 1, category: "Markets", title: "Stocks close higher after a quiet week",
               summary: "Major US indexes **finished the week higher**, led by **technology and energy shares**. Trading was lighter than usual ahead of the holidays.",
               simple: "Most big companies' shares ended the week worth a bit more, like a tide lifting most boats. Fewer people traded than normal because of the **holidays**.",
               highlight: "technology and energy shares",
               widgetSummary: "Major US indexes finished the week higher, led by technology and energy shares.",
               widgetShort: "Indexes rose, led by technology and energy shares."),
        sample(.stocks, 2, category: "Earnings", title: "Chipmaker's sales beat forecasts",
               summary: "A large chipmaker reported **quarterly sales above analysts' estimates**, driven by demand for **AI data-centre chips**. Its shares rose after the report.",
               simple: "Every three months, companies report how much they sold. This one sold more than experts guessed, mostly chips for the **computers that run AI**.",
               isBig: true, highlight: "AI data-centre chips",
               widgetSummary: "A chipmaker's quarterly sales beat estimates, driven by demand for AI data-centre chips.",
               widgetShort: "A chipmaker's sales beat estimates on demand for AI data-centre chips."),
        sample(.stocks, 3, category: "Deals", title: "Two regional banks agree to merge",
               summary: "Two regional banks agreed to combine in an **all-stock deal**, creating one of the country's **ten largest lenders**. The deal still needs regulators' approval.",
               simple: "Two banks plan to join into one, paying with their own shares instead of cash, like two teams merging rosters. Regulators still have to **say yes**.",
               highlight: "ten largest lenders",
               widgetSummary: "Two regional banks agreed to merge, creating one of the ten largest lenders.",
               widgetShort: "A bank merger would create one of the ten largest lenders."),
        sample(.stocks, 4, category: "Central banks", title: "Bond yields fall after rate comments",
               summary: "Government bond yields **dropped to a three-month low** after central bank officials said rates may **stay on hold longer**. Lower yields can make borrowing cheaper for companies.",
               simple: "A bond yield is the interest the government pays to borrow. It fell after the central bank hinted it won't change rates soon, like a store signalling prices will **stay put**.",
               highlight: "dropped to a three-month low",
               widgetSummary: "Bond yields dropped to a three-month low after officials hinted at a longer rate hold.",
               widgetShort: "Bond yields dropped to a three-month low."),
        sample(.stocks, 5, category: "Companies", title: "Retailer splits its stock ten for one",
               summary: "A major retailer announced a **10-for-1 stock split**, which gives shareholders more shares at a lower price each. The **total value of the company doesn't change**.",
               simple: "Each share becomes ten smaller ones, like cutting a pizza into more slices. You have **more slices, but the same pizza**.",
               highlight: "10-for-1 stock split",
               widgetSummary: "A major retailer announced a 10-for-1 stock split; the company's total value doesn't change.",
               widgetShort: "A major retailer announced a 10-for-1 stock split."),
    ]

    // MARK: - Politics (neutral: each side's view, no opinions)

    static let politicsTerm = Term(
        word: "Second reading",
        definition: "The stage where lawmakers debate and vote on a bill's main idea.",
        storyId: "https://example.com/skim-sample/politics-1",
        example: "Like approving a book's outline before anyone edits the chapters."
    )

    static let politicsStories: [Story] = [
        sample(.politics, 1, category: "Canada", title: "Budget bill passes second reading",
               summary: "The federal budget bill **passed second reading** and now goes to committee for study. The government says it **funds housing and health care**; opposition parties say it **spends too much** and adds to the deficit.",
               simple: "A bill has to pass several votes before it becomes law, like levels in a game. This one cleared an early level, and now a smaller group of MPs **studies it line by line**.",
               isBig: true, highlight: "passed second reading",
               widgetSummary: "The federal budget bill passed second reading and now goes to committee for study.",
               widgetShort: "The federal budget bill passed second reading."),
        sample(.politics, 2, category: "Canada", title: "Province and Ottawa sign child care deal",
               summary: "A province and the federal government signed a deal to **add 10,000 child care spaces** over five years. Supporters call it overdue; critics question **whether there are enough workers** to staff them.",
               simple: "Two levels of government agreed to share the cost of new daycare spots, like two roommates splitting a bill. The open question is **who will work there**.",
               highlight: "add 10,000 child care spaces",
               widgetSummary: "A province and Ottawa agreed to add 10,000 child care spaces over five years.",
               widgetShort: "A new deal aims to add 10,000 child care spaces."),
        sample(.politics, 3, category: "US", title: "Senate debates border funding package",
               summary: "The Senate began debate on a **border security funding package**. Supporters say it is needed to manage crossings; opponents say it lacks protections for asylum seekers. Moving forward needs **60 votes**.",
               simple: "Most big bills in the Senate need 60 of 100 votes to move ahead, like a club that needs a supermajority to change its rules. Both sides are now **making their case**.",
               highlight: "border security funding package",
               widgetSummary: "The Senate began debate on a border security funding package; moving on needs 60 votes.",
               widgetShort: "The Senate began debate on a border security funding package."),
        sample(.politics, 4, category: "US", title: "Supreme Court hears voting map case",
               summary: "The Supreme Court heard arguments over **a state's new voting map**. The state says the map follows the law; challengers say it dilutes some voters' influence. A ruling is expected by summer.",
               simple: "Voting maps decide which neighbourhoods vote together, like drawing teams on a playground. The court will decide whether this map **follows the rules**.",
               highlight: "A ruling is expected by summer",
               widgetSummary: "The Supreme Court heard a voting map case. A ruling is expected by summer.",
               widgetShort: "Voting map case heard. A ruling is expected by summer."),
        sample(.politics, 5, category: "World", title: "Climate talks end with deal on adaptation funds",
               summary: "Countries at the UN climate talks agreed to **double funding to help poorer nations adapt**. Some delegates called it a step forward; others said it falls short of what's needed.",
               simple: "Richer countries agreed to pay more to help poorer ones cope with floods and heat, like neighbours chipping in for a **shared sea wall**. Delegates disagree on whether it's enough.",
               highlight: "double funding to help poorer nations adapt",
               widgetSummary: "UN climate talks agreed to double funding to help poorer nations adapt.",
               widgetShort: "Nations agreed to double funding to help poorer nations adapt."),
    ]
}
