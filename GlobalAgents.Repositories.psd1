@{ Repositories = @(
        @{ Name = "everything-claude-code";         Url = "https://github.com/WorldFlowAI/everything-claude-code.git" },
        @{ Name = "hallmark";                       Url = "https://github.com/nutlope/hallmark.git"; SkillPath = "skills/hallmark" },
        @{ Name = "impeccable";                     Url = "https://github.com/pbakaus/impeccable.git"; SkillPath = ".agents/skills/impeccable" },
        @{ Name = "taste-skill";                    Url = "https://github.com/Leonxlnx/taste-skill.git" },
        @{ Name = "ui-ux-pro-max-skill";            Url = "https://github.com/nextlevelbuilder/ui-ux-pro-max-skill.git" },
        @{ Name = "tastecode";                      Url = "https://github.com/vishalx0707/tastecode.git" },
        @{ Name = "Anthropic-Cybersecurity-Skills"; Url = "https://github.com/mukul975/Anthropic-Cybersecurity-Skills.git" },
        @{ Name = "Claude-Code-SEO-skills";         Url = "https://github.com/VibeWithClaude/Claude-Code-SEO-skills.git" },
        @{ Name = "geo-optimizer-skill";            Url = "https://github.com/Auriti-Labs/geo-optimizer-skill.git" },
        @{ Name = "claude-seo";                     Url = "https://github.com/AgriciDaniel/claude-seo.git" },
        @{ Name = "strix";                          Url = "https://github.com/usestrix/strix.git" },
        @{ Name = "ruflo";                          Url = "https://github.com/ruvnet/ruflo.git" },
        @{ Name = "agency-agents";                  Url = "https://github.com/msitarzewski/agency-agents.git" },
        @{ Name = "deer-flow";                      Url = "https://github.com/bytedance/deer-flow.git" },
        @{ Name = "diagram-design";                 Url = "https://github.com/cathrynlavery/diagram-design.git" },
        @{ Name = "awesome-claude-design";          Url = "https://github.com/VoltAgent/awesome-claude-design.git" },
        @{ Name = "skills-emilkowalski";            Url = "https://github.com/emilkowalski/skills.git" },
        @{ Name = "img2threejs";                    Url = "https://github.com/img2threejs/img2threejs.git" },
        @{ Name = "Agent-Memory";                   Url = "https://github.com/Threesided-Studios/Agent-Memory.git" },
        @{ Name = "OpenViking";                     Url = "https://github.com/volcengine/OpenViking.git" },
        @{ Name = "browser-use";                    Url = "https://github.com/browser-use/browser-use.git" },
        @{ Name = "agent-reach";                    Url = "https://github.com/Panniantong/Agent-Reach.git" },
        @{ Name = "Scrapegraph-ai";                 Url = "https://github.com/ScrapeGraphAI/Scrapegraph-ai.git" },
        @{ Name = "awesome-harness-engineering";    Url = "https://github.com/yenanjing/awesome-harness-engineering.git" },

        # 1. Software Engineering, Coding, QA & Architecture (New)
        @{ Name = "claude-skills";                  Url = "https://github.com/Jeffallan/claude-skills.git" },
        @{ Name = "agent-skills";                   Url = "https://github.com/addyosmani/agent-skills.git" },
        @{ Name = "qa-skills";                      Url = "https://github.com/petrkindlmann/qa-skills.git" },
        @{ Name = "ponytail";                       Url = "https://github.com/DietrichGebert/ponytail.git" },
        @{ Name = "one-skill-to-rule-them-all";     Url = "https://github.com/rebelytics/one-skill-to-rule-them-all.git" },
        @{ Name = "superpowers";                    Url = "https://github.com/obra/superpowers.git" },

        # 2. Security, Reverse Engineering & Vulnerability Auditing (New)
        @{ Name = "security-audit-skill";           Url = "https://github.com/cloudflare/security-audit-skill.git" },
        @{ Name = "rea";                            Url = "https://github.com/morluto/rea.git" },

        # 3. SEO & Alternative Search Engines (New)
        @{ Name = "open-seo";                       Url = "https://github.com/every-app/open-seo.git" },

        # 4. Harness & Performance Optimization (New)
        @{ Name = "ECC";                            Url = "https://github.com/affaan-m/ECC.git" },

        # 5. Team & Git-Backed Memory & Local Code Intelligence (New)
        @{ Name = "mex";                            Url = "https://github.com/mex-memory/mex.git" },
        @{ Name = "codebase-memory-mcp";            Url = "https://github.com/DeusData/codebase-memory-mcp.git" },

        # 6. Official Ecosystem Skills (New)
        @{ Name = "skills-nvidia";                  Url = "https://github.com/NVIDIA/skills.git" },
        @{ Name = "skills-huggingface";             Url = "https://github.com/huggingface/skills.git" },
        @{ Name = "skills-anthropic";               Url = "https://github.com/anthropics/skills.git" },
        @{ Name = "awesome-copilot";                Url = "https://github.com/github/awesome-copilot.git" },
        @{ Name = "obsidian-skills";                Url = "https://github.com/kepano/obsidian-skills.git" },
        @{ Name = "vercel-agent-skills";            Url = "https://github.com/vercel-labs/agent-skills.git" },

        # 7. Terminal Coding Agents (New)
        @{ Name = "free-pi-cli";                    Url = "https://github.com/dennisonbertram/free-pi-cli.git" },

        # 8. SaaS, Growth & Vibe Engineering (New)
        @{ Name = "vibe-building-skills";           Url = "https://github.com/sanky369/vibe-building-skills.git" },

        # 9. Google Spec-First Architecture & Review Agents (New)
        @{ Name = "elephant-goldfish-model";        Url = "https://github.com/google/elephant-goldfish-model.git" },

        # 10. Memory, Context & Official Ecosystem Extensions (New)
        @{ Name = "claude-mem";                     Url = "https://github.com/thedotmack/claude-mem.git" },
        @{ Name = "claude-plugins-official";        Url = "https://github.com/anthropics/claude-plugins-official.git" },
        @{ Name = "skills-google";                  Url = "https://github.com/google/skills.git" },

        # 11. Design Systems, Image-to-Code & Frontend Extraction (New)
        @{ Name = "imagegen-skills";                Url = "https://github.com/Leonxlnx/imagegen-skills.git" },
        @{ Name = "extract-design-system";          Url = "https://github.com/arvindrk/extract-design-system.git" },

        # 12. Business, Marketing & Positioning Frameworks (New)
        @{ Name = "wondelai-skills";                Url = "https://github.com/wondelai/skills.git" }
) }