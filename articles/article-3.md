# One Real Website, $3.65 vs. $0 in API Costs: Claude Opus and Local Qwen at Work

> I asked Claude Opus and my local Qwen to build the same website. Here's what I got.

In [Part 1](https://www.linkedin.com/pulse/beyond-token-costs-running-80b-ai-coding-model-single-karel-becerra-rvwee/), I ran an 80B coding model on my own workstation. In [Part 2](https://www.linkedin.com/pulse/build-your-own-local-ai-coding-agent-claude-code-llamacpp-becerra-t0epe/), I connected it to Claude Code.

This time there are no benchmarks and no setup. I gave the same job to two models and looked at the results: a website for a fictional business called MyCompany, with a home page, blog, contact and about pages, in English, Spanish and French.

- **Claude Opus 5.5** runs in Anthropic's cloud.
- **Qwen3-Coder-Next 80B** is an open-weights model running on the RTX 4090 workstation I already had.

## The home page

**Opus** decided what the company does: it helps small Miami shops get online. The awning, the bakery and the headline all tell that story.

![Home page by Opus: the headline "Put your shop online in twelve weeks" beside an illustrated storefront with a striped awning](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//home-o.png)

**Qwen** went for a modern startup look, with a dashboard preview and a dark mode button. It's attractive, but the message could belong to almost any company.

![Home page by Qwen: the headline "Build what's next with MyCompany" above a dashboard preview with charts](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//home-q.png)

## The blog

**Opus** wrote posts for shop owners, such as "Take good shop photos with your phone", and added a search box and a topic filter. One small flaw: the two boxes are different heights.

![Blog by Opus: latest posts, a search box, a topic filter and a list of posts by date](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//blog-o.png)

**Qwen** made neat cards with topic labels. But the posts are out of date order, a stray "/" sits beside the search box, and the top menu has no link to the blog. You have to find it in the footer.

![Blog by Qwen: a search box above post cards with topic labels](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//blog-q.png)

## The team

**Opus** described three roles and left out names.

![Team section by Opus: program lead, design lead and community lead, each with a short description](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//team-o.png)

**Qwen** invented four people, complete with job titles. The cards look good, but two mistakes are easy to spot: the word "Company" is printed over the newsletter box, and a green arrow button is stuck in the top corner.

![Team section by Qwen: four cards with invented names, and a footer where the word "Company" overlaps the email box](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//team-q.png)

## The questions

This was the closest round. Both built a clean list of questions that open and close. Opus answers what a shop owner would ask, like "What does it cost?". Qwen's questions are more general.

![Questions section by Opus: four questions with short answers](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//faq-o.png)

![Questions section by Qwen: five questions, one of them open](https://github.com/karelbecerra/local-agentic-coding-stack/blob/main/illustrations//faq-q.png)

## What it took

Tokens are the small pieces of text an AI reads and writes. They are also what cloud AI services charge for.

**Claude Opus 5.5**

- Tokens written: 59,600
- Tokens read: about 2.5 million
- Model working time: 11 min 50 s
- Estimated cost at API prices: $3.62

**Qwen on my workstation**

- Tokens written: 21,100
- Tokens read: about 1.8 million
- Model working time: 9 min 6 s
- API fees: $0 *

* My real costs are electricity and a computer I already owned.

Two things stood out:

- **Opus wrote almost three times as much.** Qwen used far fewer tokens, and its site needs more fixing.
- **Most of the tokens were re-reading.** An AI agent goes back over its earlier work at every step. That repeated material was 90% of what Opus read and 98% of what Qwen read.

## So, which one won?

On the finished product, Opus. Its site has a clear idea behind it and fewer visible mistakes.

But the Qwen result is the one that surprised me. A model running on my own desktop produced a good-looking website with about nine minutes of model time and no API bill. The problems I found look like cleanup, not a reason to start over.

This was one website and one session per model, judged by what you can see on screen. It's an illustration, not a verdict.

If you want to try it yourself, everything is in the [GitHub repository](https://github.com/karelbecerra/local-agentic-coding-stack).

Looking only at the screenshots, which site would you pick? And would the difference be worth $3.62 to you?

#LocalAI #ClaudeCode #Claude #Qwen #OpenWeights #AgenticAI #WebDevelopment
