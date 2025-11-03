# 90-Day Launch Checklist

## WEEK 1-2: Foundation

### Branding & Naming
- [ ] **CRITICAL: Choose product name**
  - Recommendation: **FlowCmd** or **Runbook**
  - Alternative: DevFlow, Quikrun, Commandeer
  - ⏰ This is blocking everything else
- [ ] Register domain
  - flowcmd.dev / flowcmd.app
  - runbook.dev / runbook.app
- [ ] Register social handles
  - Twitter/X: @flowcmd or @userunbook
  - GitHub: flowcmd or runbook
  - Discord: Create server
- [ ] Design logo (quick version)
  - Consider: Simple, memorable, scalable
  - Use Figma or similar
  - Aim for 2-3 logo options

### GitHub Setup
- [ ] Rename repository
- [ ] Update README placeholder
- [ ] Add LICENSE (MIT recommended)
- [ ] Add CONTRIBUTING.md (basics)
- [ ] Setup GitHub Discussions
- [ ] Create GitHub Project board

### Cleanup
- [ ] Remove unused imports
- [ ] Clean up commented code
- [ ] Update all references (package name, descriptions)
- [ ] Verify build still passes

---

## WEEK 3-4: MVP Features & Content

### Code Features (Add These)
- [ ] **Makefile import** (High impact!)
  - Parse Makefile format
  - Auto-convert targets to workflows
  - This is your killer feature
- [ ] **Workflow templates** (10-15 examples)
  - React app (build, test, deploy)
  - Node.js (install, test, build)
  - Docker (build, run, stop)
  - Python (install, test, run)
  - Flutter (get, build, test)
  - Go (build, test, run)
  - Basic shell scripts
  - GitHub Actions
  - etc.
- [ ] **Environment variables UI**
  - Visual .env editor
  - Support for secrets
- [ ] **Export to script**
  - Generate bash/zsh from workflow

### Marketing Content
- [ ] **README** (Main selling point!)
  ```
  # FlowCmd
  Visual workflow automation for developers

  [![GitHub Stars](badge)](link)
  [![Downloads](badge)](link)

  ## What is FlowCmd?
  [One paragraph explanation]

  ## Features
  - ✨ Visual workflow builder
  - ⚡ Lightning fast
  - 🎨 Beautiful dark/light modes
  - 🔄 Cross-platform
  - 🚀 Zero config needed

  ## Quick Start
  1. Download FlowCmd
  2. Create your first workflow
  3. Click play
  4. Done!

  ## Compare to Make/Just/npm
  [Comparison table]

  ## Download
  [Links to downloads]

  ## Community
  [Discord, Twitter, GitHub]
  ```

- [ ] **Demo video** (2-3 minutes)
  - Hook (problem): "Tired of Makefiles?"
  - Solution: Visual workflow builder
  - Demo: Create workflow, execute, see output
  - Call to action: Download, try it, give feedback
  - Use ScreenFlow (macOS) or OBS (cross-platform)

- [ ] **Screenshot gallery**
  - Main dashboard
  - Creating a workflow
  - Executing a workflow
  - Terminal output
  - Dark mode variants

- [ ] **Blog post** (1500-2000 words)
  - Title: "Why I Built FlowCmd: Replacing Makefiles with Visual Workflows"
  - Or: "Making Command Automation Beautiful"
  - Topics:
    - The problem with Make
    - Why visual automation matters
    - How I built it (technical choice summary)
    - Features overview
    - Roadmap

- [ ] **Comparison guide**
  - vs Make: features, ease of use, learning curve
  - vs Just: same
  - vs npm scripts: same
  - Table format with pros/cons

---

## WEEK 5-6: Soft Launch

### Reddit
- [ ] Post to r/programming
- [ ] Post to r/devops
- [ ] Post to r/commandline
- [ ] Post to r/webdev, r/learnprogramming, etc.
- Title: "Show HN: FlowCmd - Visual workflow automation for developers"
- Be active in comments!

### Twitter/X
- [ ] Create launch thread (7-10 tweets)
  1. Hook: "Tired of Makefiles?"
  2. Problem statement
  3. Your solution
  4. Demo GIF/video
  5. Key features
  6. Download link
  7. Community link
  8. Call to action
- [ ] Share demo video
- [ ] Engage with replies

### Dev.to
- [ ] Write launch article
  - Feature your blog post content
  - Cross-promote with other platforms
  - Link to GitHub, download, video

### Hacker News (Soft Test)
- [ ] Ask HN: Get feedback on positioning
- [ ] Comment on Make/automation discussions
- [ ] Build karma before launch post

---

## WEEK 7-8: Community & Testimonials

### Community Setup
- [ ] Discord server with channels
  - #general
  - #announcements
  - #feedback
  - #showcase
  - #ideas
  - #help
- [ ] GitHub Discussions enabled
- [ ] Twitter/X handle active
- [ ] Email newsletter setup (optional)

### Beta Testing & Testimonials
- [ ] Recruit 20-30 beta testers
- [ ] Run 1-week beta period
- [ ] Collect testimonials:
  - "This replaced my Makefile"
  - "So much better than my bash scripts"
  - "Finally, visual automation"
  - Feature 3-5 quotes prominently
- [ ] Document bug fixes from beta
- [ ] Incorporate feedback

### Content Marketing
- [ ] Secondary blog posts
  - "How to migrate from Make to FlowCmd"
  - "Automating my development workflow"
  - "Why I chose FlowCmd over Just"

---

## WEEK 9-12: HackerNews Launch & Scale

### Pre-Launch (Week 9)
- [ ] **Polish everything**
  - Screenshot quality
  - Video quality (1080p+)
  - README perfection
  - Download links tested
  - Build verified
  - No broken links

- [ ] **Prepare testimonials**
  - Get 5-10 beta user quotes
  - Include names, titles, companies
  - Use in landing page + README

- [ ] **Create landing page** (optional but recommended)
  - one-page website with:
    - Product name + tagline
    - Problem/solution explanation
    - Key features
    - Screenshots
    - Demo video embed
    - Download buttons
    - Testimonials
    - Community links
    - Blog link

- [ ] **Prepare HN post**
  - Title: "Show HN: FlowCmd – Visual workflow automation for developers"
  - Description: 2-3 sentences, benefits-focused
  - Example: "Show HN: FlowCmd – Replace your Makefiles with beautiful visual workflows. Write automation without config files. Cross-platform desktop app with live terminal integration."

### Launch Day (Week 9-10)
- [ ] Post to HackerNews
  - Time: **Tuesday or Wednesday, 9-11am EST**
  - Category: Show HN
  - Point out in title that it's open source
  - Link to GitHub (not landing page)

- [ ] Be present in comments
  - Respond to all questions
  - Answer criticism honestly
  - Show you care

- [ ] Parallel postings
  - Product Hunt (optional, same day or next day)
  - Reddit r/programming
  - Twitter/X thread

### Post-Launch (Week 10-12)
- [ ] Monitor analytics
  - GitHub traffic
  - Website analytics
  - Community growth

- [ ] Engage with new community
  - Answer all GitHub issues
  - Welcome Discord members
  - Highlight user workflows

- [ ] Iteration based on feedback
  - Ship bug fixes
  - Address feature requests
  - Improve docs based on questions

- [ ] Secondary content
  - "FlowCmd is live on HackerNews!" blog post
  - Thank you post to community
  - Results summary (stars, users, feedback)

---

## Key Messages & Talking Points

### Elevator Pitch (10 seconds)
> "FlowCmd is a visual workflow automation tool for developers. Create complex automation without Makefiles or config files. Think Make, but with a beautiful UI."

### Short Pitch (30 seconds)
> "FlowCmd replaces Makefiles with a visual, cross-platform desktop app. Build automation workflows by chaining commands visually. Execute with real-time terminal feedback. No config files, no syntax hell—just beautiful automation."

### Long Pitch (2 minutes)
> "The problem: Developers hate Makefiles. Tab/space issues, cryptic syntax, hard to maintain, impossible to share.

> My solution: FlowCmd is a visual workflow automation tool that replaces Make. Drag and drop to create complex workflows. Chain shell commands, delays, file operations. Get real-time terminal feedback as workflows execute. It works on macOS, Windows, and Linux.

> Key features: Zero-config (no YAML, no Makefile syntax), visual workflow builder, live terminal integration, command history, beautiful dark/light modes, local storage with version control support.

> Why it matters: Developers spend hours writing and maintaining automation. FlowCmd makes this beautiful and easy. Whether you're managing Makefiles, npm scripts, Dockerfiles, or shell scripts—FlowCmd unifies everything in one beautiful interface.

> Open source, free to use, and we're just getting started."

---

## Content Ideas for Ongoing Growth

### Blog Post Ideas
1. "Makefile Alternatives in 2025"
2. "From 10 Minutes to 10 Seconds: Automating My Dev Workflow"
3. "Visual Shell Scripts: The Missing Link"
4. "How to Migrate from Make to FlowCmd"
5. "Task Runners Compared: Make vs Just vs npm vs FlowCmd"
6. "Why I Built FlowCmd (Technical Deep Dive)"

### Video Ideas
1. Demo walkthrough (2 min)
2. Makefile → FlowCmd migration (5 min)
3. Advanced workflows tutorial (10 min)
4. Feature spotlight series (2-3 min each)
5. User stories / testimonials (3-4 min each)

### Social Media Content
1. Before/after GIFs (Makefile syntax vs visual UI)
2. Feature announcements with screenshots
3. Community showcase (user workflows)
4. Memes about Makefile pain
5. Daily tips for automation
6. Poll: What's your automation pain point?

### Community Engagement
1. Weekly "Feature Friday"
2. Monthly community calls
3. User workflow showcase
4. GitHub discussions for feature requests
5. Discord trivia/games
6. Newsletter with tips and tricks

---

## Success Metrics to Track

### Daily
- [ ] GitHub stars (track trending)
- [ ] Discord member count
- [ ] Website traffic
- [ ] Social media engagement

### Weekly
- [ ] Downloads
- [ ] Active users
- [ ] GitHub issues / pull requests
- [ ] Community engagement

### Monthly
- [ ] Total downloads
- [ ] Total GitHub stars
- [ ] Retention rate (30-day active users)
- [ ] User testimonials collected
- [ ] New features shipped

---

## Critical Do's and Don'ts

### ✅ DO THIS
- Ship early, iterate often
- Be transparent about limitations
- Respond to every comment/issue
- Celebrate community contributions
- Focus on user feedback
- Make it easy to get started
- Keep the main loop simple
- Dogfood your own product
- Document everything
- Build in public

### ❌ DON'T DO THIS
- Don't oversell features you don't have
- Don't ignore negative feedback
- Don't go silent for weeks
- Don't make the product complicated
- Don't focus only on features
- Don't ignore macOS/Windows/Linux parity
- Don't hide behind a paywall too early
- Don't build features nobody asked for
- Don't abandon the project
- Don't fight with the community

---

## Budget & Resources

### Minimal Budget Option (~$500)
- Domain: $15/year
- Logo design: Fiverr $50-100
- Screenshots/GIFs: Free tools
- Video: ScreenFlow (macOS $70) or OBS (free)
- No ads needed

### Moderate Budget ($2,000)
- All above +
- Professional logo design: $300-500
- Landing page design: $500-1000
- Early marketing ads: $500

### Recommended: Minimal Budget
You don't need money to launch. You need:
1. Time (plan for 100+ hours over 90 days)
2. Passion (believe in the product)
3. Community (build with others)
4. Persistence (ship weekly)

---

## Final Notes

**This checklist is your roadmap.** But remember:
- Perfection is the enemy of shipping
- Your first version won't be perfect—that's okay
- Community feedback > your assumptions
- Consistency > big gestures
- Shipping > planning

**Start with Week 1-2 this week.** Don't wait for perfection. Get the name, rename the repo, start the README. Everything flows from there.

**You've got this.** 🚀
