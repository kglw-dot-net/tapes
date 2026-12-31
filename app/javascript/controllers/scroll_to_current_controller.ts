import { Controller } from "@hotwired/stimulus"

// centres the current target of a horizontal scrolling strip
export default class ScrollToCurrentController extends Controller<HTMLElement> {
    static targets = ["current"];

    declare readonly hasCurrentTarget: boolean;
    declare readonly currentTarget: HTMLElement;

    connect() {
        if (!this.hasCurrentTarget) return;

        const containerRect = this.element.getBoundingClientRect();
        const itemRect = this.currentTarget.getBoundingClientRect();

        this.element.scrollLeft += (itemRect.left + itemRect.width / 2) - (containerRect.left + containerRect.width / 2);
    }
}
