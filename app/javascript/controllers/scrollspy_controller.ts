import { Controller } from "@hotwired/stimulus"

export default class ScrollspyController extends Controller<HTMLElement> {
    static targets = ["container", "link"];

    declare readonly containerTarget: HTMLElement;
    declare readonly linkTargets: HTMLAnchorElement[];

    declare frame: number | null;
    declare jumpingUntil: number;
    declare current: HTMLAnchorElement | null;

    connect() {
        this.frame = null;
        this.jumpingUntil = 0;
        this.current = null;

        window.addEventListener("scroll", this.onScroll, { passive: true });
        window.addEventListener("resize", this.onScroll, { passive: true });

        this.update();
    }

    disconnect() {
        window.removeEventListener("scroll", this.onScroll);
        window.removeEventListener("resize", this.onScroll);

        if (this.frame != null) cancelAnimationFrame(this.frame);
    }

    jump(event: MouseEvent) {
        const link = event.currentTarget as HTMLAnchorElement;
        const section = this.sectionFor(link);

        if (section == null) return;

        event.preventDefault();

        this.jumpingUntil = performance.now() + 1000;
        this.select(link);

        history.replaceState(history.state, "", link.hash);
        window.scrollTo({ top: window.scrollY + section.getBoundingClientRect().top - this.offset(), behavior: "smooth" });
    }

    onScroll = () => {
        if (this.frame != null) return;

        this.frame = requestAnimationFrame(() => {
            this.frame = null;
            this.update();
        });
    }

    update() {
        if (performance.now() < this.jumpingUntil) {
            this.jumpingUntil = Math.max(this.jumpingUntil, performance.now() + 150);
            return;
        }

        const line = this.offset() + 1;
        let active = this.linkTargets[0];

        for (const link of this.linkTargets) {
            const section = this.sectionFor(link);
            if (section != null && section.getBoundingClientRect().top <= line) active = link;
        }

        const atBottom = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 2;
        if (atBottom && window.scrollY > 0) active = this.linkTargets[this.linkTargets.length - 1];

        this.select(active);
    }

    select(link: HTMLAnchorElement | undefined) {
        if (link == null || link === this.current) return;

        this.current?.removeAttribute("aria-current");
        link.setAttribute("aria-current", "true");
        this.current = link;

        const containerRect = this.containerTarget.getBoundingClientRect();
        const linkRect = link.getBoundingClientRect();

        const dx = (linkRect.left + linkRect.width / 2) - (containerRect.left + containerRect.width / 2);

        this.containerTarget.scrollBy({ left: dx, behavior: "smooth" });
    }

    offset(): number {
        return parseFloat(getComputedStyle(this.element).top) + this.element.offsetHeight + 12;
    }

    sectionFor(link: HTMLAnchorElement): HTMLElement | null {
        return document.getElementById(decodeURIComponent(link.hash.slice(1)));
    }
}
