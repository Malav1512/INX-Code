import { LightningElement, api, wire } from 'lwc';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';


export default class quoteRefreshOnSync extends LightningElement {
    @api recordId;

    channelName = '/event/Quote_Refresh_Event__e';
    subscription = null;

    connectedCallback() {
        this.registerErrorListener();
        this.subscribeToEvent();
    }

    disconnectedCallback() {
        this.unsubscribeFromEvent();
    }

    subscribeToEvent() {
        subscribe(this.channelName, -1, (message) => {
            const payload = message.data.payload;
            console.log(' Platform Event received:', payload);

            // Ensure this event is for THIS quote
            if (payload.QuoteId__c === this.recordId) {
                console.log(' Matching quote event received');

                this.showToast(
                    'Quote Synced',
                    'Quote synced successfully. Refreshing…',
                    'success'
                );

                // Refresh UI
                setTimeout(() => {
                    window.location.reload();
                }, 500);
            }
        }).then(response => {
            this.subscription = response;
            console.log(' Subscribed to Quote_Refresh_Event__e');
        });
    }

    unsubscribeFromEvent() {
        if (this.subscription) {
            unsubscribe(this.subscription, () => {
                console.log(' Unsubscribed from event');
            });
        }
    }

    registerErrorListener() {
        onError(error => {
            console.error('EMP API error: ', JSON.stringify(error));
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({ title, message, variant })
        );
    }
}