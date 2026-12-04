# Koala — Growth Plan

## The Opportunity
Duolingo ignores the languages travelers actually need. Koala's wedge: be the best app for learning Georgian, Uzbek, Khmer, Lao, Burmese, and Kazakh — languages with zero good learning options and passionate, growing travel communities.

---

## Phase 1 — Build the Wedge (Next 4 weeks)

**Goal:** Have a working, quality product for Georgian and Uzbek.

### Content
- [ ] Add Georgian curriculum (Units 1–3: greetings, getting around, food/cafés)
- [ ] Add Uzbek curriculum (Units 1–3: same structure)
- [ ] Hire a Georgian native speaker on iTalki/Upwork (~$75) to review and fix Georgian content
- [ ] Hire an Uzbek native speaker (~$75) to review and fix Uzbek content
- [ ] Post in r/solotravel, r/georgia, r/uzbekistan asking "what phrases do you wish you knew before your trip?" — turn answers into curriculum

### App
- [ ] Add Georgian and Uzbek to the onboarding language picker
- [ ] Add a "flag this" button on every exercise so users can report errors
- [ ] Log which exercises users fail (struggle data) — store in Firestore
- [ ] Add Georgian and Uzbek to conversation scenarios

---

## Phase 2 — Get 500 Real Users (Weeks 5–10)

**Goal:** Prove people want this before spending money on App Store or investors.

### Distribution
- [ ] TikTok: document learning Georgian before a real trip — show the outcome, not the app being built
- [ ] Post in travel subreddits (r/solotravel, r/digitalnomad, r/georgia, r/uzbekistan)
- [ ] Find travel bloggers who cover the Caucasus/Central Asia and offer free premium access
- [ ] Facebook groups for expats in Tbilisi and Tashkent
- [ ] Don't show the AI behind it — show the result: "I learned enough Georgian in 2 weeks to get around Tbilisi"

### Metrics to track
- Daily active users
- Lesson completion rate
- Day 7 retention (do people come back after a week?)
- Which languages are most popular

---

## Phase 3 — iOS App (Weeks 8–12, parallel with Phase 2)

**Goal:** Get on the App Store — web apps aren't taken seriously by investors or mainstream users.

### Steps
1. Free up ~12GB disk space and install Xcode from the App Store
2. Run `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer`
3. Run `sudo xcodebuild -runFirstLaunch`
4. Install CocoaPods: `sudo gem install cocoapods`
5. Sign up for Apple Developer Program ($99/year) at developer.apple.com
6. Configure bundle ID and signing in Xcode
7. Build and submit to App Store

---

## Phase 4 — Content Moat (Ongoing)

The goal is content that gets better over time and can't be cold-replicated by a competitor.

### Flywheel
Real users → struggle data → content fixes → better product → more users

### Actions
- [ ] Record native audio for the 50 most important phrases per language ($100/language on Fiverr)
- [ ] Use flagged exercises to improve weak content monthly
- [ ] Add travel-specific scenarios based on real traveler feedback
- [ ] Add more languages: Khmer, Lao, Burmese, Kazakh (each takes ~1 week)

---

## Phase 5 — Investor Pitch (After 500 engaged users)

**What you'll have by then:**
- iOS app live on the App Store
- 2–4 languages nobody else has
- Real retention data
- A content improvement flywheel started
- A clear story: "We're Duolingo for the languages travelers actually need"

**What investors care about at pre-seed:**
- Retention (do users come back day 7, day 30?)
- Clear wedge (you have it)
- TAM: 100M+ international travelers/year, $6B language learning market
- Why you (you shipped fast, you understand the gap)

---

## Monetization Model

| Tier | Price | What's included |
|---|---|---|
| Free | $0 | 3 languages, 5 hearts, basic lessons |
| Premium | $8/month | All languages, unlimited hearts, offline mode, native audio |
| Lifetime | $80 | Everything, forever |

RevenueCat is already in the codebase — this is a configuration task, not a build task.

---

## Cost Structure (at scale)

| Cost | Estimate |
|---|---|
| Claude API (conversation) | ~$0.01/session |
| OpenAI TTS | ~$0.001/lesson |
| Firebase | Free up to 10K users |
| Cloudflare Workers | Free tier covers early growth |

**Key insight:** Pre-generate all static lesson content and store it — only use live AI for the conversation tab. This cuts AI costs by ~80% at scale.

---

## The Moat Summary

| What protects you | Why competitors can't copy it |
|---|---|
| Native speaker reviewed content | Requires time + money per language |
| User struggle data | Accumulates only with real users |
| Travel community trust | First mover owns the audience |
| Brand (Koala = travel languages) | Brand takes time to build |
| Native audio recordings | Expensive to replicate at scale |
