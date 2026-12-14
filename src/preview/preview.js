"use strict";

// Renders bridge.markdown into #content. The bridge is the C++ PreviewBridge,
// reached over a QWebChannel; its properties arrive with every change.
(function () {
    let bridge = null;

    const katexOptions = {
        throwOnError: false,
        // Warnings about non-standard LaTeX would only fill the console.
        strict: "ignore",
    };

    // texmath lets inline $…$ run across other dollar signs, so in
    // "costs $5 and $10, or $x$" it swallows "5 and $10, or $x" as one
    // (broken) formula. Unescaped dollars cannot occur inside inline math, so
    // stop the content at the first one; \$ and other escapes still pass.
    const inlineDollar = window.texmath.rules.dollars.inline
        .find((rule) => rule.name === "math_inline");
    const mathChar = String.raw`(?:[^\s\\$]|\\[\s\S])`;
    inlineDollar.rex = new RegExp(String.raw`\$(${mathChar}|${mathChar}(?:[^$\\]|\\[\s\S])*?${mathChar})\$`, "gy");

    const md = window.markdownit({
        // Raw HTML is always shown as text (spec 4.4).
        html: false,
        linkify: true,
        typographer: false,
    });
    md.use(window.texmath, {
        engine: window.katex,
        delimiters: ["dollars", "brackets"],
        katexOptions: katexOptions,
    });

    // texmath falls back to plain text when KaTeX throws despite
    // throwOnError: false; give that path the same look as a parse error.
    const escapeHtml = (text) => md.utils.escapeHtml(text);
    function typeset(tex, displayMode, options) {
        options.displayMode = displayMode;
        try {
            return window.katex.renderToString(tex, options);
        } catch (error) {
            return '<span class="katex-error" title="' + escapeHtml(String(error.message))
                + '">' + escapeHtml(tex) + "</span>";
        }
    }

    // KaTeX is most of the cost of a render, and nearly every formula is the
    // same as last time. Keep what the previous render typeset; anything not
    // used for a whole render is dropped, so the cache stays the size of the
    // document while an expression is being typed.
    const mathCache = { current: new Map(), previous: new Map() };
    window.texmath.render = function (tex, displayMode, options) {
        const key = (displayMode ? "D" : "I") + tex;
        let html = mathCache.current.get(key);
        if (html === undefined)
            html = mathCache.previous.get(key);
        if (html === undefined)
            html = typeset(tex, displayMode, options);
        mathCache.current.set(key, html);
        return html;
    };

    // GFM task lists: a list item whose text starts with "[ ] " or "[x] ".
    md.core.ruler.after("inline", "task_lists", function (state) {
        const tokens = state.tokens;
        for (let i = 2; i < tokens.length; i++) {
            const inline = tokens[i];
            if (inline.type !== "inline" || tokens[i - 1].type !== "paragraph_open"
                    || tokens[i - 2].type !== "list_item_open")
                continue;
            const match = /^\[([ xX])\][ \t]/.exec(inline.content);
            const first = inline.children[0];
            if (!match || !first || first.type !== "text" || !first.content.startsWith(match[0]))
                continue;
            first.content = first.content.slice(match[0].length);
            const checkbox = new state.Token("html_inline", "", 0);
            checkbox.content = '<input type="checkbox" disabled'
                + (match[1] === " " ? "" : " checked") + ">";
            inline.children.unshift(checkbox);
            tokens[i - 2].attrJoin("class", "task-list-item");
        }
    });

    // Graphviz (spec 4.11): a fence whose language is dot or graphviz is
    // drawn as SVG by Viz.js, Graphviz compiled to WebAssembly. The script
    // is 1.3 MB, so it loads the first time a document has a graph, and
    // until it is ready the fence shows as code. Like KaTeX's, the output is
    // cached by source for one render.
    const graphLanguages = ["dot", "graphviz"];
    const graphs = {
        viz: null,
        state: "idle",      // idle, loading, ready or failed
        pending: false,     // this render showed a graph as code while loading
        current: new Map(),
        previous: new Map(),
    };

    function loadGraphviz() {
        if (graphs.state !== "idle")
            return;
        graphs.state = "loading";
        const settle = (viz) => {
            graphs.viz = viz;
            graphs.state = viz ? "ready" : "failed";
            if (bridge)
                render();
        };
        const script = document.createElement("script");
        script.src = "vendor/viz/viz-global.js";
        script.onload = () => window.Viz.instance().then(settle, () => settle(null));
        script.onerror = () => settle(null);
        document.head.append(script);
    }

    // The source in the accent colour, with the message under it; Mermaid
    // diagrams use it too.
    function graphError(source, message) {
        return '<figure class="diagram-error" title="' + escapeHtml(message) + '">'
            + "<pre><code>" + escapeHtml(source) + "</code></pre>"
            + "<figcaption>" + escapeHtml(message) + "</figcaption></figure>";
    }

    // Graphviz draws in black on white. The background goes (bgcolor is
    // transparent), and black becomes the text colour, so a graph follows
    // the theme and prints dark on paper. Its labels are measured as
    // Courier and shown in the page's mono font, which has the same
    // advance. Links and anything else that could act are dropped: the
    // page never navigates.
    const svgNamespace = "http://www.w3.org/2000/svg";
    function themedSvg(svgText) {
        const svg = new DOMParser().parseFromString(svgText, "image/svg+xml").documentElement;
        if (svg.namespaceURI !== svgNamespace || svg.localName !== "svg")
            return null;
        for (const node of [...svg.querySelectorAll("script, foreignObject, image")])
            node.remove();
        for (const link of [...svg.querySelectorAll("a")])
            link.replaceWith(...link.childNodes);
        for (const element of [svg, ...svg.querySelectorAll("*")]) {
            for (const attribute of [...element.attributes]) {
                const name = attribute.name.toLowerCase();
                const value = attribute.value.trim().toLowerCase();
                if (name.startsWith("on") || name.endsWith("href"))
                    element.removeAttribute(attribute.name);
                else if ((name === "fill" || name === "stroke") && (value === "black" || value === "#000000"))
                    element.setAttribute(attribute.name, "currentColor");
                else if (name === "font-family" && value === "courier,monospace")
                    element.removeAttribute(attribute.name);
            }
        }
        // Sized in em from Graphviz's points, so the graph follows the text
        // size: at the default 20 px, the same size Graphviz meant.
        for (const dimension of ["width", "height"]) {
            const points = parseFloat(svg.getAttribute(dimension));
            if (points > 0)
                svg.setAttribute(dimension, (points * 4 / 3 / 20).toFixed(3) + "em");
        }
        return new XMLSerializer().serializeToString(svg);
    }

    function typesetGraph(source) {
        let result;
        try {
            result = graphs.viz.render(source, {
                format: "svg",
                graphAttributes: { bgcolor: "transparent", fontname: "Courier" },
                nodeAttributes: { fontname: "Courier" },
                edgeAttributes: { fontname: "Courier" },
            });
        } catch (error) {
            return graphError(source, String(error.message || error));
        }
        if (result.status !== "success") {
            const messages = result.errors.filter((error) => error.level === "error")
                .map((error) => error.message.trim());
            return graphError(source, messages.join("\n") || "Graphviz could not draw this graph");
        }
        const svg = themedSvg(result.output);
        if (!svg)
            return graphError(source, "Graphviz could not draw this graph");
        return '<div class="graphviz">' + svg + "</div>";
    }

    // Mermaid (spec 4.12): a fence whose language is mermaid is drawn by
    // Mermaid. It is 5.7 MB, so like Viz.js it loads the first time a
    // document has a diagram. Unlike Viz.js it draws asynchronously, and it
    // lays out in the page with the page's fonts: a diagram shows as code
    // while it is drawn in the background, one at a time, and the page
    // renders again once every diagram it wants is ready.
    const diagrams = {
        state: "idle",      // idle, loading, ready or failed
        pending: false,     // this render showed a diagram as code
        drawn: new Map(),   // source -> HTML
        wanted: new Set(),  // sources this render asked for and lacked
        used: new Set(),
        drawing: false,
        changed: false,
        serial: 0,
    };

    // Mermaid works out its colours itself, so it is given stand-ins and
    // they are swapped for the page's variables afterwards. A diagram then
    // follows the theme live and prints in the light palette, with no
    // redraw. The stand-ins are greys no diagram is likely to name: Mermaid
    // derives further colours from them by turning the hue, and a grey's
    // hue turns to the same grey, not to a stray pink. Mermaid may write a
    // colour as hex, rgb() or rgba(); a translucent one keeps its alpha.
    const diagramColours = [
        ["#e7e7e7", "var(--fg)"],
        ["#181818", "var(--bg)"],
        ["#8f8f8f", "var(--muted)"],
        ["#2b2b2b", "var(--code-bg)"],
        ["#212121", "color-mix(in srgb, var(--fg) 4%, transparent)"],
        ["#5a5a5a", "var(--accent)"],
    ].map(([hex, variable]) => ({ hex, variable, channel: parseInt(hex.slice(1, 3), 16) }));
    const [fgStandIn, bgStandIn, mutedStandIn, nodeStandIn, clusterStandIn, accentStandIn] =
        diagramColours.map((colour) => colour.hex);
    const diagramColourPattern = new RegExp(diagramColours.map(({ hex, channel }) =>
        hex + "\\b|rgba?\\(\\s*" + channel + "\\s*,\\s*" + channel + "\\s*,\\s*" + channel
            + "\\s*(?:,\\s*([\\d.]+%?)\\s*)?\\)").join("|"), "gi");
    function swapDiagramColours(text) {
        return text.replace(diagramColourPattern, (match) => {
            const lower = match.toLowerCase();
            const channel = lower.startsWith("#") ? parseInt(lower.slice(1, 3), 16)
                                                  : parseInt(lower.replace(/^rgba?\(\s*/, ""), 10);
            const colour = diagramColours.find((candidate) => candidate.channel === channel);
            const alpha = /,[^,]*,[^,]*,\s*([\d.]+)(%?)/.exec(lower);
            if (!alpha)
                return colour.variable;
            const percent = alpha[2] ? parseFloat(alpha[1]) : parseFloat(alpha[1]) * 100;
            return percent >= 100 ? colour.variable
                : "color-mix(in srgb, " + colour.variable + " " + percent + "%, transparent)";
        });
    }

    function loadMermaid() {
        if (diagrams.state !== "idle")
            return;
        diagrams.state = "loading";
        const settle = (ok) => {
            diagrams.state = ok ? "ready" : "failed";
            if (ok)
                drawDiagrams();
            else if (bridge)
                render();
        };
        const script = document.createElement("script");
        script.src = "vendor/mermaid/mermaid.min.js";
        script.onload = () => {
            try {
                window.mermaid.initialize({
                    startOnLoad: false,
                    // Labels are text, and click handlers and links are off.
                    securityLevel: "strict",
                    suppressErrorRendering: true,
                    theme: "base",
                    // Mermaid wraps labels at 200 px, which is about 20
                    // characters of a mono font at 16 px: labels with line
                    // breaks of their own came out five lines tall. 400 px
                    // lets those breaks decide.
                    flowchart: { wrappingWidth: 400 },
                    fontFamily: '"iA Writer Mono S", monospace',
                    themeVariables: {
                        fontFamily: '"iA Writer Mono S", monospace',
                        fontSize: "16px",
                        background: bgStandIn,
                        primaryColor: nodeStandIn,
                        secondaryColor: nodeStandIn,
                        tertiaryColor: clusterStandIn,
                        mainBkg: nodeStandIn,
                        clusterBkg: clusterStandIn,
                        primaryTextColor: fgStandIn,
                        secondaryTextColor: fgStandIn,
                        tertiaryTextColor: fgStandIn,
                        textColor: fgStandIn,
                        nodeTextColor: fgStandIn,
                        titleColor: fgStandIn,
                        lineColor: fgStandIn,
                        primaryBorderColor: mutedStandIn,
                        secondaryBorderColor: mutedStandIn,
                        tertiaryBorderColor: mutedStandIn,
                        nodeBorder: mutedStandIn,
                        clusterBorder: mutedStandIn,
                        edgeLabelBackground: bgStandIn,
                        noteBkgColor: clusterStandIn,
                        noteTextColor: fgStandIn,
                        noteBorderColor: accentStandIn,
                    },
                });
                settle(true);
            } catch (error) {
                settle(false);
            }
        };
        script.onerror = () => settle(false);
        document.head.append(script);
    }

    // Mermaid's SVG is HTML (labels are <foreignObject>s holding HTML, with
    // unclosed <br>s), so it is parsed as HTML. What strict mode already
    // keeps out is checked again: no links, scripts or handlers.
    function themedDiagram(svgText) {
        const template = document.createElement("template");
        template.innerHTML = svgText;
        const svg = template.content.querySelector("svg");
        if (!svg)
            return null;
        for (const node of [...svg.querySelectorAll("script, image, iframe, object, embed")])
            node.remove();
        for (const link of [...svg.querySelectorAll("a")])
            link.replaceWith(...link.childNodes);
        for (const element of [svg, ...svg.querySelectorAll("*")]) {
            // Strict mode ignores a click line but still marks the node,
            // which would give it a pointer for nothing.
            element.classList.remove("clickable");
            for (const attribute of [...element.attributes]) {
                const name = attribute.name.toLowerCase();
                if (name.startsWith("on") || name.endsWith("href") || name === "src")
                    element.removeAttribute(attribute.name);
            }
            // A presentation attribute can't hold var(), a style can.
            for (const property of ["fill", "stroke", "color"]) {
                const value = element.getAttribute(property);
                if (value && swapDiagramColours(value) !== value) {
                    element.removeAttribute(property);
                    element.style.setProperty(property, swapDiagramColours(value));
                }
            }
        }
        return svg;
    }

    // Mermaid's own frame (the viewBox) can miss part of the drawing: a node
    // outside a subgraph it links into may be laid out above and left of
    // it, and came out cut in half. So the drawing is measured in the page,
    // out of sight, and the frame set to what is really there, with
    // Mermaid's own 8 px of padding.
    //
    // Mermaid lays out at 16 px; sized in em, a diagram follows the text
    // size, and at the default 20 px it is the size Mermaid meant. Like a
    // graph, a wide diagram scrolls rather than shrinking out of legibility.
    function fitDiagram(svg) {
        const scratch = document.createElement("div");
        scratch.style.cssText = "position: absolute; left: 0; top: 0; visibility: hidden;";
        scratch.append(svg);
        document.body.append(scratch);
        try {
            const box = svg.getBBox();
            if (!(box.width > 0 && box.height > 0))
                return false;
            const padding = 8;
            const frame = [box.x - padding, box.y - padding,
                           box.width + 2 * padding, box.height + 2 * padding];
            svg.setAttribute("viewBox", frame.map((n) => n.toFixed(3)).join(" "));
            svg.removeAttribute("style");
            svg.setAttribute("width", (frame[2] / 20).toFixed(3) + "em");
            svg.setAttribute("height", (frame[3] / 20).toFixed(3) + "em");
            return true;
        } finally {
            scratch.remove();
        }
    }

    async function drawDiagram(source) {
        const id = "omalorem-mermaid-" + ++diagrams.serial;
        try {
            const result = await window.mermaid.render(id, source);
            const svg = themedDiagram(result.svg);
            if (!svg || !fitDiagram(svg))
                return graphError(source, "Mermaid could not draw this diagram");
            return '<div class="mermaid">' + swapDiagramColours(svg.outerHTML) + "</div>";
        } catch (error) {
            return graphError(source, String((error && error.message) || error).trim()
                || "Mermaid could not draw this diagram");
        } finally {
            // Mermaid measures in a scratch element of its own; on an error
            // it can be left behind.
            for (const stray of document.querySelectorAll("#d" + id + ", #" + id))
                if (!stray.closest("#content"))
                    stray.remove();
        }
    }

    // Draws the diagrams the last render wanted, one at a time, then renders
    // again. A diagram typed past while it waited is no longer wanted and
    // is skipped.
    function drawDiagrams() {
        if (diagrams.state !== "ready" || diagrams.drawing)
            return;
        const next = [...diagrams.wanted].find((source) => !diagrams.drawn.has(source));
        if (next === undefined) {
            if (diagrams.changed && bridge) {
                diagrams.changed = false;
                render();
            }
            return;
        }
        diagrams.drawing = true;
        drawDiagram(next).then((html) => {
            diagrams.drawn.set(next, html);
            diagrams.changed = true;
            diagrams.drawing = false;
            drawDiagrams();
        });
    }

    function renderDiagram(tokens, index, options, env, self) {
        const source = tokens[index].content;
        if (diagrams.state === "failed")
            return graphError(source, "Mermaid could not be loaded");
        const html = diagrams.drawn.get(source);
        if (html !== undefined) {
            diagrams.used.add(source);
            return html;
        }
        diagrams.wanted.add(source);
        diagrams.pending = true;
        return renderFence(tokens, index, options, env, self);
    }

    const renderFence = md.renderer.rules.fence;
    md.renderer.rules.fence = function (tokens, index, options, env, self) {
        const token = tokens[index];
        const language = token.info.trim().split(/\s+/)[0].toLowerCase();
        if (language === "mermaid")
            return renderDiagram(tokens, index, options, env, self);
        if (!graphLanguages.includes(language))
            return renderFence(tokens, index, options, env, self);
        if (graphs.state === "failed")
            return graphError(token.content, "Graphviz could not be loaded");
        if (graphs.state !== "ready") {
            graphs.pending = true;
            loadGraphviz();
            return renderFence(tokens, index, options, env, self);
        }
        let html = graphs.current.get(token.content);
        if (html === undefined)
            html = graphs.previous.get(token.content);
        if (html === undefined)
            html = typesetGraph(token.content);
        graphs.current.set(token.content, html);
        return html;
    };

    // Headings get GitHub-style ids, so [link](#some-heading) scrolls to
    // them: the text lower-cased, punctuation dropped, spaces as hyphens,
    // and -1, -2… on repeats.
    md.core.ruler.push("heading_ids", function (state) {
        const used = new Map();
        const tokens = state.tokens;
        for (let i = 0; i < tokens.length - 1; i++) {
            if (tokens[i].type !== "heading_open")
                continue;
            const text = (tokens[i + 1].children || [])
                .filter((child) => ["text", "code_inline", "math_inline"].includes(child.type))
                .map((child) => child.content)
                .join("");
            const base = text.trim().toLowerCase()
                .replace(/[^\p{L}\p{N}\s_-]/gu, "")
                .replace(/\s/g, "-");
            const count = used.get(base) || 0;
            used.set(base, count + 1);
            tokens[i].attrSet("id", count ? base + "-" + count : base);
        }
    });

    // An image inside the document's folder (a relative path, or a file:
    // URL) is served through omalorem-doc:, which maps only to that folder.
    // Returns a reason instead when the image is not shown.
    function documentImage(source, baseUrl) {
        if (!baseUrl)
            return { reason: "Save the document to show its images" };
        let url;
        try {
            url = new URL(source, baseUrl);
        } catch (error) {
            return { reason: "Not an image path" };
        }
        if (url.protocol !== "file:")
            return { reason: "Remote images are not shown" };
        // The URL parser has already resolved any `..`; the scheme handler
        // checks again, symlinks included.
        const folder = new URL(baseUrl).pathname;
        if (url.host !== "" || !url.pathname.startsWith(folder) || url.pathname === folder)
            return { reason: "Only images in the document's folder are shown" };
        return { src: "omalorem-doc:/" + url.pathname.slice(folder.length) };
    }

    // markdown-it drops file: URLs outright, but spec 4.4 shows a file:
    // image inside the folder. Let them through: images go through the
    // rule below, and the bridge refuses file: links when clicked.
    const validateLink = md.validateLink;
    md.validateLink = (url) => /^file:/i.test(url.trim()) || validateLink(url);

    // A link to a Markdown file in the document's folder opens that document
    // (spec 4.5). The page only marks the ones that look followable, for the
    // dotted underline and the click; C++ checks the rule again, and it is
    // what knows whether the file is really there.
    function isDocumentLink(href, baseUrl) {
        if (!baseUrl || !href || href.startsWith("#"))
            return false;
        let url;
        try {
            url = new URL(href, baseUrl);
        } catch (error) {
            return false;
        }
        if (url.protocol !== "file:" || url.host !== "")
            return false;
        const folder = new URL(baseUrl).pathname;
        return url.pathname.startsWith(folder)
            && /\.(md|markdown)$/i.test(decodeURIComponent(url.pathname));
    }

    const renderLink = md.renderer.rules.link_open
        || function (tokens, index, options, env, self) {
            return self.renderToken(tokens, index, options);
        };
    md.renderer.rules.link_open = function (tokens, index, options, env, self) {
        const token = tokens[index];
        if (isDocumentLink(token.attrGet("href"), env.baseUrl))
            token.attrJoin("class", "document-link");
        return renderLink(tokens, index, options, env, self);
    };

    // Anything else is a small placeholder with the alt text (spec 4.4).
    const renderImage = md.renderer.rules.image;
    md.renderer.rules.image = function (tokens, index, options, env, self) {
        const token = tokens[index];
        const image = documentImage(token.attrGet("src"), env.baseUrl);
        if (image.src) {
            token.attrSet("src", image.src);
            return renderImage(tokens, index, options, env, self);
        }
        const alt = self.renderInlineAsText(token.children, options, env) || "image";
        return '<span class="image-placeholder" role="img" title="' + escapeHtml(image.reason)
            + '" aria-label="' + escapeHtml(alt) + '">' + escapeHtml(alt) + "</span>";
    };

    const content = () => document.getElementById("content");

    // Splits the token stream into top-level blocks, each with its source
    // lines and its HTML. A block is everything from a level-0 token to the
    // token that closes it; fences, math blocks and rules are one token.
    function renderBlocks(markdown, env) {
        const tokens = md.parse(markdown, env);
        const blocks = [];
        let start = 0;
        let depth = 0;
        for (let i = 0; i < tokens.length; i++) {
            depth += tokens[i].nesting;
            if (depth !== 0)
                continue;
            const blockTokens = tokens.slice(start, i + 1);
            const map = tokens[start].map || [0, 0];
            blocks.push({
                html: md.renderer.render(blockTokens, md.options, env),
                line: map[0],
                lineEnd: map[1],
            });
            start = i + 1;
        }
        return blocks;
    }

    // Parses the HTML of every new block in one go. The comment before each
    // block marks where it starts: raw HTML is escaped (html: false), so no
    // block can contain a comment of its own. A block that renders to other
    // than exactly one element is wrapped, so each block is one node.
    function createNodes(blocks) {
        const template = document.createElement("template");
        template.innerHTML = blocks.map((block) => "<!--block-->" + block.html).join("");
        const nodes = [];
        let parts = null;
        const finish = () => {
            if (parts === null)
                return;
            const elements = parts.filter((node) => node.nodeType === Node.ELEMENT_NODE);
            let node = elements[0];
            if (elements.length !== 1) {
                node = document.createElement("div");
                node.append(...parts);
            }
            nodes.push(node);
        };
        for (const node of [...template.content.childNodes]) {
            if (node.nodeType === Node.COMMENT_NODE) {
                finish();
                parts = [];
            } else {
                parts.push(node);
            }
        }
        finish();
        return nodes;
    }

    // Patches #content so it shows the new blocks. A block whose HTML is
    // unchanged keeps its DOM node, typeset math and all; the key leaves out
    // the source lines, which are set on the nodes afterwards, so typing
    // above a block doesn't count as changing it.
    function patch(container, blocks) {
        const unused = new Map();
        for (const node of container.children) {
            const queue = unused.get(node.omaloremKey);
            if (queue)
                queue.push(node);
            else
                unused.set(node.omaloremKey, [node]);
        }

        const nodes = blocks.map((block) => {
            const queue = unused.get(block.html);
            return queue && queue.length ? queue.shift() : null;
        });
        const fresh = blocks.filter((block, i) => nodes[i] === null);
        const created = createNodes(fresh);
        for (let i = 0, next = 0; i < nodes.length; i++) {
            if (nodes[i] === null) {
                nodes[i] = created[next++];
                nodes[i].omaloremKey = blocks[i].html;
            }
        }

        // Drop what went away first, so the walk below only ever inserts
        // the new blocks and never shuffles the ones that stay.
        for (const queue of unused.values()) {
            for (const node of queue)
                node.remove();
        }
        let cursor = container.firstChild;
        for (const node of nodes) {
            if (node === cursor)
                cursor = cursor.nextSibling;
            else
                container.insertBefore(node, cursor);
        }

        blocks.forEach((block, i) => {
            const data = nodes[i].dataset;
            if (data.sourceLine !== String(block.line))
                data.sourceLine = block.line;
            if (data.sourceLineEnd !== String(block.lineEnd))
                data.sourceLineEnd = block.lineEnd;
        });
        return { blocks: blocks.length, created: fresh.length };
    }

    // Timing and counts of the last render, for the tests and the
    // performance budget in spec 5.4.
    const stats = { lastRender: null, renders: 0, repaints: 0 };
    window.omaloremPreview = stats;
    // Whether Graphviz has loaded, for the tests.
    Object.defineProperty(stats, "graphviz", { get: () => graphs.state });
    Object.defineProperty(stats, "mermaid", { get: () => diagrams.state });

    // Makes Chromium send a fresh frame although nothing on the page has
    // changed. When the window comes back from a hidden workspace, Qt may
    // have dropped the last frame, and the view stays black until the page
    // paints again (a scroll did it). An opacity this close to 1 can't be
    // seen, but it is a change, so the compositor draws two new frames.
    stats.repaint = function () {
        stats.repaints++;
        const style = document.documentElement.style;
        style.opacity = "0.9999";
        requestAnimationFrame(() => requestAnimationFrame(() => {
            style.opacity = "";
        }));
    };

    // Scroll sync (editor → preview). The page-y of a fractional source
    // line: inside a block, the same fraction of the way through its lines;
    // between blocks (blank lines), the same fraction of the gap.
    function positionOfLine(line) {
        const nodes = content().children;
        if (!nodes.length)
            return 0;
        // The last block that starts at or before the line.
        let low = 0;
        let high = nodes.length - 1;
        while (low < high) {
            const middle = (low + high + 1) >> 1;
            if (Number(nodes[middle].dataset.sourceLine) <= line)
                low = middle;
            else
                high = middle - 1;
        }
        const node = nodes[low];
        const start = Number(node.dataset.sourceLine);
        const end = Number(node.dataset.sourceLineEnd);
        const box = node.getBoundingClientRect();
        const offset = document.scrollingElement.scrollTop;
        if (line < start)
            return 0;
        if (line < end)
            return offset + box.top + (line - start) / Math.max(1, end - start) * box.height;
        const next = nodes[low + 1];
        if (!next)
            return offset + box.bottom;
        const nextStart = Number(next.dataset.sourceLine);
        const nextTop = next.getBoundingClientRect().top;
        const gap = (line - end) / Math.max(1, nextStart - end);
        return offset + box.bottom + Math.min(1, gap) * (nextTop - box.bottom);
    }

    // The inverse of positionOfLine: the fractional source line at the top of
    // the view, measured at the same point the editor probes (its own top
    // margin below the view's top), so the two agree about what "the top" is.
    function lineAtTop() {
        const nodes = content().children;
        if (!nodes.length)
            return 0;
        const offset = document.scrollingElement.scrollTop;
        const margin = parseFloat(getComputedStyle(content()).paddingTop) || 0;
        const target = offset + margin;
        const pageTop = (node) => offset + node.getBoundingClientRect().top;

        // The last block that starts at or above the target.
        let low = 0;
        let high = nodes.length - 1;
        while (low < high) {
            const middle = (low + high + 1) >> 1;
            if (pageTop(nodes[middle]) <= target)
                low = middle;
            else
                high = middle - 1;
        }
        const node = nodes[low];
        const box = node.getBoundingClientRect();
        const top = offset + box.top;
        const bottom = offset + box.bottom;
        const start = Number(node.dataset.sourceLine);
        const end = Number(node.dataset.sourceLineEnd);
        if (target <= top)
            return start;
        if (target < bottom && box.height > 0)
            return start + (target - top) / box.height * Math.max(1, end - start);

        // Past this block: in the blank lines before the next one.
        const next = nodes[low + 1];
        if (!next)
            return end;
        const gap = pageTop(next) - bottom;
        const nextStart = Number(next.dataset.sourceLine);
        const fraction = gap > 0 ? Math.min(1, (target - bottom) / gap) : 1;
        return end + fraction * Math.max(0, nextStart - end);
    }

    // The preview follows the editor until the reader scrolls the preview
    // themselves, and again as soon as the editor scrolls. While following,
    // anything that moves the layout (a render, a resize, fonts arriving)
    // re-applies the sync; otherwise the page stays where the reader put it.
    let following = true;

    function applySourceLine() {
        const margin = parseFloat(getComputedStyle(content()).paddingTop) || 0;
        document.scrollingElement.scrollTop =
            Math.max(0, positionOfLine(bridge.sourceLine || 0) - margin);
    }

    function followEditor() {
        following = true;
        applySourceLine();
    }

    function resync() {
        if (following && bridge)
            applySourceLine();
    }

    const stopFollowing = () => { following = false; };
    const scrollKeys = ["ArrowUp", "ArrowDown", "PageUp", "PageDown", "Home", "End", " "];
    document.addEventListener("wheel", stopFollowing, { passive: true });
    document.addEventListener("touchstart", stopFollowing, { passive: true });
    document.addEventListener("pointerdown", stopFollowing);
    document.addEventListener("keydown", (event) => {
        if (scrollKeys.includes(event.key))
            stopFollowing();
    });
    window.addEventListener("resize", resync);
    document.fonts.addEventListener("loadingdone", resync);

    // While the reader is scrolling the preview, the editor follows it
    // (spec 4.4). One report per frame is enough; the editor moves in whole
    // pixels anyway, and this crosses the channel.
    let reportPending = false;
    window.addEventListener("scroll", function () {
        if (following || !bridge || reportPending)
            return;
        reportPending = true;
        requestAnimationFrame(function () {
            reportPending = false;
            // `following` can have gone back to true in the meantime, if the
            // editor scrolled; then it leads again and this report is stale.
            if (!following && bridge)
                bridge.scrolledTo(lineAtTop());
        });
    }, { passive: true });

    function render() {
        const started = performance.now();
        const scroller = document.scrollingElement;
        const scrollTop = scroller.scrollTop;
        mathCache.previous = mathCache.current;
        mathCache.current = new Map();
        graphs.previous = graphs.current;
        graphs.current = new Map();
        graphs.pending = false;
        diagrams.pending = false;
        diagrams.wanted = new Set();
        diagrams.used = new Set();

        const container = content();
        const blocks = renderBlocks(bridge.markdown, { baseUrl: bridge.baseUrl });
        const result = patch(container, blocks);
        if (following)
            applySourceLine();
        else
            scroller.scrollTop = scrollTop;
        // Reading layout here makes the timing include it, as the budget does.
        void container.offsetHeight;
        result.ms = performance.now() - started;
        stats.lastRender = result;
        stats.renders++;
        // Drawn diagrams no longer in the document are dropped.
        for (const source of [...diagrams.drawn.keys()]) {
            if (!diagrams.used.has(source))
                diagrams.drawn.delete(source);
        }
        if (diagrams.pending) {
            loadMermaid();
            drawDiagrams();
        }
        // A graph or diagram still showing as code isn't the finished page;
        // the render once they are drawn acknowledges instead.
        if (!graphs.pending && !diagrams.pending)
            acknowledge(bridge.markdownRevision);
    }

    // Tells the bridge a revision is on the page once its fonts and images
    // have loaded, which is what a PDF of it needs. An image that never
    // answers holds this up for at most three seconds.
    function acknowledge(revision) {
        const images = [...document.images].filter((image) => !image.complete)
            .map((image) => new Promise((resolve) => {
                image.addEventListener("load", resolve, { once: true });
                image.addEventListener("error", resolve, { once: true });
            }));
        const settled = Promise.all([document.fonts.ready, ...images]);
        const timeout = new Promise((resolve) => setTimeout(resolve, 3000));
        Promise.race([settled, timeout]).then(() => {
            if (bridge && bridge.markdownRevision === revision)
                bridge.rendered(revision);
        });
    }

    // Print (spec 5.5). The page margins here and in preview.css's @page must
    // match. A display formula wider than the printed column is scaled down
    // to fit (--print-zoom, used only by the print stylesheet), since paper
    // can't scroll. Proper handling of wide formulas is a future feature.
    const printMarginMm = 20;
    const printFontPx = 11 * 96 / 72;
    stats.preparePrint = function (pageWidthMm) {
        const columnPx = (pageWidthMm - 2 * printMarginMm) * 96 / 25.4;
        const screenFontPx = parseFloat(getComputedStyle(document.documentElement).fontSize) || 20;
        let scaled = 0;
        for (const display of document.querySelectorAll("#content .katex-display")) {
            const printedWidth = display.scrollWidth * printFontPx / screenFontPx;
            const zoom = Math.min(1, columnPx / printedWidth);
            if (zoom < 1) {
                display.style.setProperty("--print-zoom", zoom.toFixed(4));
                scaled++;
            } else {
                display.style.removeProperty("--print-zoom");
            }
        }
        return scaled;
    };

    function applyTheme() {
        const theme = bridge.theme || {};
        const style = document.documentElement.style;
        for (const key of ["bg", "fg", "accent", "selection", "muted"]) {
            if (theme[key])
                style.setProperty("--" + key, theme[key]);
        }
        style.colorScheme = theme.dark === false ? "light" : "dark";
    }

    function applyTextScale() {
        const scale = bridge.textScale > 0 ? bridge.textScale : 1;
        document.documentElement.style.setProperty("--base-size", 20 * scale + "px");
    }

    function applyFontFamily() {
        document.documentElement.dataset.font = bridge.fontFamily || "mono";
    }

    // The editor's measure, so the two columns stay the same width.
    function applyMeasure() {
        const characters = bridge.columnCharacters > 0 ? bridge.columnCharacters : 65;
        document.documentElement.style.setProperty("--measure", characters + "ch");
    }

    // The page never navigates: in-page anchors scroll, links into the
    // document's folder ask the editor to open that document, and everything
    // else is handed to the bridge, which opens only http(s) and mailto.
    function handleLinkClick(event) {
        const link = event.target.closest && event.target.closest("a[href]");
        if (!link)
            return;
        event.preventDefault();
        const href = link.getAttribute("href");
        if (href.startsWith("#")) {
            const target = document.getElementById(decodeURIComponent(href.slice(1)));
            if (target) {
                // The reader moved the preview; don't pull it back.
                stopFollowing();
                target.scrollIntoView();
            }
            return;
        }
        if (!bridge)
            return;
        if (link.classList.contains("document-link")) {
            // The href as written; the bridge resolves it against the folder.
            bridge.openDocument(href);
            return;
        }
        if (event.type === "click")
            bridge.openLink(link.href);
    }

    document.addEventListener("click", handleLinkClick);
    document.addEventListener("auxclick", handleLinkClick);

    // The mouse's back and forward buttons walk the documents visited.
    document.addEventListener("auxclick", function (event) {
        if (!bridge || (event.button !== 3 && event.button !== 4))
            return;
        event.preventDefault();
        if (event.button === 3)
            bridge.navigateBack();
        else
            bridge.navigateForward();
    });

    function connect() {
        new QWebChannel(qt.webChannelTransport, function (channel) {
            bridge = channel.objects.bridge;
            applyTheme();
            applyTextScale();
            applyFontFamily();
            applyMeasure();
            render();
            bridge.markdownChanged.connect(render);
            bridge.sourceLineChanged.connect(followEditor);
            bridge.scrollToRequested.connect(function (fragment) {
                const target = document.getElementById(decodeURIComponent(fragment));
                if (!target)
                    return;
                // As with an anchor click: the reader asked for this spot.
                stopFollowing();
                target.scrollIntoView();
            });
            bridge.baseUrlChanged.connect(render);
            bridge.themeChanged.connect(applyTheme);
            bridge.textScaleChanged.connect(applyTextScale);
            bridge.fontFamilyChanged.connect(applyFontFamily);
            bridge.columnCharactersChanged.connect(applyMeasure);
            bridge.ready();
        });
    }

    if (document.readyState === "loading")
        document.addEventListener("DOMContentLoaded", connect);
    else
        connect();
})();
