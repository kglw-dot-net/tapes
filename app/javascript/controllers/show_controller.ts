import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ['recordingCard', 'showNotes', 'showNotesMoreButton', 'about', 'aboutToggle']

    declare readonly recordingCardTargets: HTMLElement[];

    declare readonly showNotesTarget: HTMLElement;
    declare readonly hasShowNotesTarget: boolean;

    declare readonly showNotesMoreButtonTarget: HTMLElement;

    declare readonly aboutTarget: HTMLElement;
    declare readonly hasAboutTarget: boolean;

    declare readonly aboutToggleTarget: HTMLElement;

    declare selectedRecordingId: string;

    connect() {
        if (this.playlistElements().length > 0) {
            this.orderRecordingsByPreference();
            this.showRecording(this.initialRecording(), false);
        }

        this.updateNotesButton();

        window.addEventListener('player:show-recording', this.showRecordingFromPlayer);
    }

    disconnect() {
        window.removeEventListener('player:show-recording', this.showRecordingFromPlayer);
    }

    showRecordingFromPlayer = (event: CustomEvent<{ id: string }>) => {
        if (this.hasRecording(event.detail.id))
            this.showRecording(event.detail.id, true);
    }

    playlistElements() {
        return [...this.element.querySelectorAll<HTMLElement>('[data-controller="playlist"]')];
    }

    hasRecording(id: string | undefined) {
        return !!id && this.playlistElements().some(playlist => playlist.dataset.playlistId === id);
    }

    updateNotesButton() {
        if (!this.hasShowNotesTarget || !this.showNotesTarget.classList.contains('line-clamp-5')) return;

        const isTruncated = this.showNotesTarget.offsetHeight < this.showNotesTarget.scrollHeight;

        this.showNotesMoreButtonTarget.classList.toggle('hidden', !isTruncated);
    }

    toggleNotes() {
        const expanded = this.showNotesTarget.classList.toggle('line-clamp-5') === false;

        this.showNotesMoreButtonTarget.innerText = expanded ? 'Read less' : 'Read more';
        this.showNotesMoreButtonTarget.setAttribute('aria-expanded', String(expanded));
    }

    toggleAbout() {
        if (!this.hasAboutTarget) return;

        const open = this.aboutTarget.classList.toggle('is-open');

        this.aboutToggleTarget.innerText = open ? 'Hide' : 'Show';
        this.aboutToggleTarget.setAttribute('aria-expanded', String(open));
        this.aboutToggleTarget.setAttribute('aria-label', `${open ? 'Hide' : 'Show'} About this show`);

        if (open) this.updateNotesButton();
    }

    settings() {
        let settings = JSON.parse(localStorage.getItem('settings')) || { };

        settings.prefRecTypes = settings.prefRecTypes || ["SBD", "MTX", "AUD", "Mixed"];
        settings.favouriteTapers = settings.favouriteTapers || [];

        return settings;
    }

    orderRecordingsByPreference() {
        if (this.recordingCardTargets.length === 0) return;

        const types: string[] = this.settings().prefRecTypes;
        const rank = (card: HTMLElement) => {
            const index = types.indexOf(card.dataset.type);
            return index === -1 ? types.length : index;
        };

        const cards = [...this.recordingCardTargets];
        const sorted = [...cards].sort((a, b) => rank(a) - rank(b));
        if (sorted.every((card, i) => card === cards[i])) return;

        const row = cards[0].parentElement;
        sorted.forEach(card => row.appendChild(card));
    }

    initialRecording() {
        const fromAddress = decodeURIComponent(window.location.hash.slice(1));
        if (this.hasRecording(fromAddress)) return fromAddress;

        const playing = document.documentElement.dataset.playingRecording;
        if (this.hasRecording(playing)) return playing;

        return this.selectRecordingFromPreferences();
    }

    selectRecordingFromPreferences() {
        const settings = this.settings();

        let availableRecordings = this.playlistElements()
            .map((playlist) =>
              ({
                  id: playlist.dataset.playlistId,
                  taper: playlist.dataset.recordingTaper,
                  type: playlist.dataset.recordingType,
                  incomplete: playlist.dataset.recordingIncomplete === 'true'
              })
            )
            .sort((a, b) => {
                if (a.incomplete !== b.incomplete)
                    return Number(a.incomplete) - Number(b.incomplete);

                let aRecType = settings.prefRecTypes.indexOf(a.type);
                let bRecType = settings.prefRecTypes.indexOf(b.type);

                if (aRecType !== bRecType)
                    return Math.sign(aRecType - bRecType);

                let aFav = settings.favouriteTapers.includes(a.taper) ? 0 : 1;
                let bFav = settings.favouriteTapers.includes(b.taper) ? 0 : 1;

                return Math.sign(aFav - bFav);
            });

        return availableRecordings[0].id;
    }

    selectRecording(event: Event) {
        const recordingId = (event.currentTarget as HTMLElement).dataset.recordingId;

        this.showRecording(recordingId, true);

        history.replaceState(history.state, '', `#${encodeURIComponent(recordingId)}`);
    }

    playFullShow() {
        const selected = this.recordingCardTargets.find(card => card.dataset.recordingId === this.selectedRecordingId);

        if (selected?.classList.contains('is-playing')) {
            window.dispatchEvent(new CustomEvent('player:play-pause'));
            return;
        }

        (this.element.querySelector(`[data-controller="playlist"][data-playlist-id="${this.selectedRecordingId}"] .track`) as HTMLElement)?.click();
    }

    showRecording(recordingId: string, smooth: boolean) {
        this.selectedRecordingId = recordingId;

        this.recordingCardTargets.forEach(card => {
            card.setAttribute('aria-pressed', String(card.dataset.recordingId === recordingId));
        });

        this.scrollCardIntoView(this.recordingCardTargets.find(card => card.dataset.recordingId === recordingId), smooth);

        [...this.element.querySelectorAll('[data-controller="playlist"]')].forEach((playlistElement: HTMLElement) => {
            playlistElement.classList.toggle('hidden', playlistElement.dataset.playlistId !== recordingId);
        });
    }

    scrollCardIntoView(card: HTMLElement | undefined, smooth: boolean) {
        const row = card?.parentElement;
        if (!row || row.scrollWidth <= row.clientWidth) return;

        row.scrollTo({ left: card.offsetLeft - row.offsetLeft, behavior: smooth ? 'smooth' : 'instant' });
    }
}
