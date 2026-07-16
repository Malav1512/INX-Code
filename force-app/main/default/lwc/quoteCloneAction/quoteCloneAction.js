import { LightningElement, api, track } from 'lwc';
import { NavigationMixin }        from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent }         from 'lightning/platformShowToastEvent';
import cloneSelectedQuote         from '@salesforce/apex/QuoteCloneSelectorController.cloneSelectedQuote';
import getQuoteInfo               from '@salesforce/apex/QuoteCloneSelectorController.getQuoteInfo';

const PROPOSAL_SENT = 'Proposal Sent';

export default class QuoteCloneAction extends NavigationMixin(LightningElement) {

    _recordId;

    @api
    set recordId(value) {
        this._recordId = value;
        if (value) {
            this._loadQuoteInfo(value);
        }
    }

    get recordId() {
        return this._recordId;
    }

    @track isLoadingInfo     = false;
    @track showBlockedMessage = false;
    @track showConfirmation  = false;
    @track isLoading         = false;
    @track hasError          = false;
    @track errorMessage      = '';
    @track quoteSubStage     = '';

    async _loadQuoteInfo(quoteId) {
        this.isLoadingInfo = true;
        try {
            const info = await getQuoteInfo({ quoteId });

            const hasIpq = !!info.ipqNumber; // non-blank IPQ number = IPQ exists

            if (hasIpq && info.subStage !== PROPOSAL_SENT) {
                // Block cloning — IPQ exists but wrong stage
                this.quoteSubStage     = info.subStage || '(empty)';
                this.showBlockedMessage = true;
            } else {
                // Either no IPQ, or IPQ is Proposal Sent → allow clone
                this.showConfirmation = true;
            }
        } catch (err) {
            this.hasError     = true;
            this.errorMessage = this._extractError(err);
        } finally {
            this.isLoadingInfo = false;
        }
    }

    handleConfirm() {
        this.showConfirmation = false;
        this._clone();
    }

    // User clicked "Cancel"
    handleClose() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    async _clone() {
        if (!this.recordId) {
            this.hasError     = true;
            this.errorMessage = 'Record ID not available. Please close and try again.';
            return;
        }
        this.isLoading = true;
        this.hasError  = false;

        try {
            const newQuoteId = await cloneSelectedQuote({ quoteId: this.recordId });

            this.dispatchEvent(new ShowToastEvent({
                title   : 'Quote Cloned',
                message : 'Quote cloned successfully.',
                variant : 'success',
            }));

            this[NavigationMixin.Navigate]({
                type      : 'standard__recordPage',
                attributes: {
                    recordId  : newQuoteId,
                    actionName: 'view',
                },
            });

            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                this.dispatchEvent(new CloseActionScreenEvent());
            }, 100);
        } catch (err) {
            // Always show in component UI, never raw technical message
            this.hasError     = true;
            this.errorMessage = this._extractError(err);
        } finally {
            this.isLoading = false;
        }
    }

    _extractError(err) {
        if (!err) return 'An unexpected error occurred. Please try again.';

        // 1. pageErrors array (DML / validation rule errors)
        if (err.body?.pageErrors?.length > 0) {
            return err.body.pageErrors.map(e => e.message).join(' ');
        }

        // 2. fieldErrors object (field-level validation rules)
        if (err.body?.fieldErrors) {
            const msgs = Object.values(err.body.fieldErrors)
                .flat()
                .map(e => e.message)
                .filter(Boolean);
            if (msgs.length > 0) return msgs.join(' ');
        }

        // 3. Standard AuraHandledException / body message — strip technical prefixes
        if (err.body?.message) {
            return this._cleanMessage(err.body.message);
        }

        // 4. Plain JS Error
        if (err.message) {
            return this._cleanMessage(err.message);
        }

        return 'An unexpected error occurred. Please try again.';
    }

    _cleanMessage(msg) {
        if (!msg) return 'An unexpected error occurred. Please try again.';

        // Strip Apex exception class prefixes
        const prefixesToStrip = [
            'System.AuraHandledException: ',
            'AuraHandledException: ',
            'System.DmlException: ',
            'DmlException: ',
            'Script-thrown exception: ',
        ];
        let cleaned = msg;
        for (const prefix of prefixesToStrip) {
            if (cleaned.startsWith(prefix)) {
                cleaned = cleaned.slice(prefix.length);
            }
        }

        // Strip "Insert failed. First exception on row X; first error: FIELD_CUSTOM_VALIDATION_EXCEPTION,"
        const validationMatch = cleaned.match(
            /FIELD_CUSTOM_VALIDATION_EXCEPTION,\s*(.+?):\s*\[/
        );
        if (validationMatch) return validationMatch[1].trim();

        // Strip generic DML prefix patterns like "Insert failed. First exception on row 0;"
        const dmlMatch = cleaned.match(/first error:\s*[A-Z_]+,\s*(.+?)(?::\s*\[|$)/);
        if (dmlMatch) return dmlMatch[1].trim();

        return cleaned.trim();
    }
}