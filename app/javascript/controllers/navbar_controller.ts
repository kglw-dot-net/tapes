import { Controller } from "@hotwired/stimulus"

export default class NavbarController extends Controller<HTMLElement> {
    static values = { transparentAtTop: Boolean }

    declare readonly transparentAtTopValue: boolean;

    connect() {
        if (!this.transparentAtTopValue) return;

        this.update();
        window.addEventListener("scroll", this.update, { passive: true });
    }

    disconnect() {
        window.removeEventListener("scroll", this.update);
    }

    update = () => {
        this.element.classList.toggle("at-top", window.scrollY <= 0);
    }
}
