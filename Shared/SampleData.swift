import Foundation

/// Built-in stories so the UI works before networking or an API key is set up.
nonisolated enum SampleData {
    /// All sample stories are dated the day the brief is made, so they show as "Today".
    static func brief(for date: Date = Date()) -> Brief {
        let today = Brief.shortDate(date)
        let dated = stories.map { story in
            var story = story
            story.date = today
            return story
        }
        return Brief(day: DayKey.string(for: date), generatedAt: date, kind: .sample, stories: dated, term: term)
    }

    static let term = Term(
        word: "Supply chain attack",
        definition: "Hacking one shared supplier to reach every company that uses it.",
        storyId: "https://www.techmeme.com",
        example: "It's like poisoning one flour mill to reach every bakery that buys its flour."
    )

    static let stories: [Story] = [
        Story(
            topic: .ai,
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
            topic: .robotics,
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
            topic: .apple,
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
            topic: .security,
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
            topic: .bigTech,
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
}
