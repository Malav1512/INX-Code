import { LightningElement, api } from 'lwc';

export default class KbLatestUpdates extends LightningElement {
    @api updates = [];

    get hasUpdates() {
        return this.updates && this.updates.length > 0;
    }

    get formattedUpdates() {
        if (!this.updates) return [];
        return this.updates.map(upd => {
            return {
                ...upd,
                linkLabel: upd.Description__c || 'Click here to learn more.'
            };
        });
    }

    handleUpdateClick(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            window.open(url, '_blank');
        }
    }
}
