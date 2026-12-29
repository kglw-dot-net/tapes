import { Controller } from "@hotwired/stimulus"

export default class ScrollFadeController extends Controller<HTMLElement> {
    declare resizeObserver: ResizeObserver;

    connect() {
        this.update();
        this.element.addEventListener("scroll", this.update);

        this.resizeObserver = new ResizeObserver(this.update);
        this.resizeObserver.observe(this.element);
        [...this.element.children].forEach(child => this.resizeObserver.observe(child));
    }

    disconnect() {
        this.element.removeEventListener("scroll", this.update);
        this.resizeObserver?.disconnect();
    }

    update = () => {
        const scrollDistance = 80;
        const percentToCover = 4;

        const maxScroll = this.element.scrollWidth - this.element.clientWidth;

        if (maxScroll <= 0) {
            this.element.style.maskImage = "none";
            return;
        }

        const leftOpacity = Math.min(this.element.scrollLeft / scrollDistance, 1);
        const rightOpacity = Math.min((maxScroll - this.element.scrollLeft) / scrollDistance, 1);

        this.element.style.maskImage =
            `linear-gradient(
                to right, 
                transparent, 
                black ${percentToCover*leftOpacity}%, 
                black ${100-(percentToCover*rightOpacity)}%, 
                transparent
            )`;
    }
}