import { LightningElement, api } from 'lwc';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import userId from '@salesforce/user/Id';

const CHANNEL = '/event/LMS_Toast_Event__e';

export default class LmsToastListener extends LightningElement {

    @api recordId; // Set automatically when placed on a record page

    _subscription = null;

    connectedCallback() {
        this._subscribeToEvent();
        onError(error => {
            console.error('LmsToastListener empApi error:', error);
        });
    }

    disconnectedCallback() {
        if (this._subscription) {
            unsubscribe(this._subscription, response => {
                console.log('LmsToastListener unsubscribed:', response);
            });
            this._subscription = null;
        }
    }

    _subscribeToEvent() {
        // -1 means subscribe from tip (latest events only, not replays)
        subscribe(CHANNEL, -1, event => {
            this._handleEvent(event);
        }).then(subscription => {
            this._subscription = subscription;
        }).catch(error => {
            console.error('LmsToastListener subscribe error:', error);
        });
    }

    _handleEvent(event) {
        const payload = event.data.payload;

        // Only show toast to the user who triggered the LMS sync
        // If Target_User_Id__c is blank, show to everyone (broadcast)
        if (payload.Target_User_Id__c && payload.Target_User_Id__c !== userId) {
            return;
        }

        const toastVariant = payload.Toast_Type__c || 'info';
        const toastTitle  = payload.Title__c   || 'LMS Notification';
        const toastMsg    = payload.Message__c  || '';

        this.dispatchEvent(
            new ShowToastEvent({
                title:   toastTitle,
                message: toastMsg,
                variant: toastVariant,  // 'success' | 'error' | 'warning' | 'info'
                mode:    'sticky'       // stays on screen until dismissed
            })
        );
    }
}