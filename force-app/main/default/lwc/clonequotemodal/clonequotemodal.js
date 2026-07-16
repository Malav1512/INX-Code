import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent }         from 'lightning/platformShowToastEvent';
import { NavigationMixin }        from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import getQuotesForOpportunity    from '@salesforce/apex/QuoteCloneSelectorController.getQuotesForOpportunity';
import cloneSelectedQuote         from '@salesforce/apex/QuoteCloneSelectorController.cloneSelectedQuote';

export default class CloneQuoteModal extends NavigationMixin(LightningElement) {

    // ── Props ──────────────────────────────────────────────────────────────
    /**
     * Injected automatically by Salesforce on both surfaces:
     *   • Opportunity page  → Opportunity Id
     *   • Quote quick action → Quote Id
     */
    @api recordId;

    /**
     * 'opportunity' (default) → picker modal embedded in parent LWC
     * 'quote'                 → quick action on Quote page, direct clone
     *
     * Set via js-meta.xml property default or parent attribute.
     */
    @api context = 'opportunity';

    // ── isOpen — only used in opportunity context ──────────────────────────
    _isOpen = false;
    @api
    get isOpen() { return this._isOpen; }
    set isOpen(val) {
        const prev  = this._isOpen;
        this._isOpen = val;
        if (val && !prev) {
            // Defer to avoid mutating @track inside a render cycle
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            Promise.resolve().then(() => {
                this._resetState();
                this._loadQuoteList();
            });
        }
    }

    // ── Quick-action entry point ───────────────────────────────────────────
    // connectedCallback fires as soon as Salesforce mounts the component
    // inside the quick-action modal. No isOpen prop needed.
    connectedCallback() {
        if (this.context === 'quote') {
            this._directClone();
        }
    }

    // ── Internal state ─────────────────────────────────────────────────────
    @track isLoading    = false;
    @track isSaving     = false;
    @track hasError     = false;
    @track errorMessage = '';
    @track quotes       = [];
    @track selectedId   = null;

    // ── Getters ────────────────────────────────────────────────────────────
    get isQuoteContext() { return this.context === 'quote'; }
    get hasQuotes()      { return !this.isLoading && !this.hasError && this.quotes.length > 0; }
    get hasNoQuotes()    { return !this.isLoading && !this.hasError && this.quotes.length === 0; }
    get selectedQuote()  { return this.quotes.find(q => q.id === this.selectedId) || null; }
    get isSaveDisabled() { return this.isSaving || !this.selectedId; }
    get saveLabel()      { return this.isSaving ? 'Cloning…' : 'Clone Quote'; }

    // ══════════════════════════════════════════════════════════════════════
    // QUOTE CONTEXT — direct clone, no picker
    // ══════════════════════════════════════════════════════════════════════
    async _directClone() {
        this.isLoading = true;
        this.isSaving  = true;
        try {
            const newQuoteId = await cloneSelectedQuote({ quoteId: this.recordId });
            this.dispatchEvent(new ShowToastEvent({
                title   : 'Quote Cloned',
                message : 'Quote cloned successfully. Redirecting…',
                variant : 'success',
            }));
            this[NavigationMixin.Navigate]({
                type      : 'standard__recordPage',
                attributes: { recordId: newQuoteId, actionName: 'view' },
            });
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                this.dispatchEvent(new CloseActionScreenEvent());
            }, 100);
        } catch (err) {
            // Stay inside the quick-action panel and show the error
            this.hasError     = true;
            this.errorMessage = this._extractError(err);
        } finally {
            this.isLoading = false;
            this.isSaving  = false;
        }
    }

    // ══════════════════════════════════════════════════════════════════════
    // OPPORTUNITY CONTEXT — quote picker
    // ══════════════════════════════════════════════════════════════════════
    async _loadQuoteList() {
        this.isLoading = true;
        try {
            const raw    = await getQuotesForOpportunity({ opportunityId: this.recordId });
            this.quotes  = (raw || []).map(q => this._buildVM(q));
        } catch (err) {
            this.hasError     = true;
            this.errorMessage = this._extractError(err);
        } finally {
            this.isLoading = false;
        }
    }

    selectQuote(event) {
        if (this.isSaving) return;
        const id = event.currentTarget.dataset.id;
        this.selectedId = id;
        this.quotes = this.quotes.map(q => ({
            ...q,
            isSelected : q.id === id,
            itemClass  : this._cardClass(q.id === id),
            radioClass : this._radioClass(q.id === id),
        }));
    }

    async handleSave() {
        if (!this.selectedId || this.isSaving) return;
        this.isSaving = true;
        try {
            const newQuoteId = await cloneSelectedQuote({ quoteId: this.selectedId });
            this.dispatchEvent(new ShowToastEvent({
                title   : 'Quote Cloned',
                message : 'The selected quote has been cloned successfully.',
                variant : 'success',
            }));
            this[NavigationMixin.Navigate]({
                type      : 'standard__recordPage',
                attributes: { recordId: newQuoteId, actionName: 'view' },
            });
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                this._closeOpportunityModal();
            }, 100);
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title   : 'Clone Failed',
                message : this._extractError(err),
                variant : 'error',
                mode    : 'sticky',
            }));
        } finally {
            this.isSaving = false;
        }
    }

    // ── Close handlers ─────────────────────────────────────────────────────
    closeModal() {
        if (this.isSaving) return;
        if (this.isQuoteContext) {
            // Quick action: let Salesforce close the panel
            this.dispatchEvent(new CloseActionScreenEvent());
        } else {
            this._closeOpportunityModal();
        }
    }

    _closeOpportunityModal() {
        this.dispatchEvent(new CustomEvent('close'));
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        Promise.resolve().then(() => this._resetState());
    }

    _resetState() {
        this.quotes       = [];
        this.selectedId   = null;
        this.hasError     = false;
        this.errorMessage = '';
        this.isLoading    = false;
        this.isSaving     = false;
    }

    // ── View-model helpers ─────────────────────────────────────────────────
    _buildVM(q) {
        const sel = q.id === this.selectedId;
        return {
            id           : q.id,
            name         : q.name,
            subStage     : q.subStage     || '—',
            currencyCode : q.currencyCode || '',
            formattedDate: q.createdDate
                ? new Date(q.createdDate).toLocaleDateString('en-GB', {
                      day: '2-digit', month: 'short', year: 'numeric'
                  })
                : '',
            isSelected : sel,
            itemClass  : this._cardClass(sel),
            radioClass : this._radioClass(sel),
        };
    }

    _cardClass(sel)  { return `quote-card${sel ? ' quote-card--selected' : ''}`; }
    _radioClass(sel) { return `radio-dot${sel ? ' radio-dot--checked' : ''}`; }

    _extractError(err) {
        if (!err)              return 'An unknown error occurred.';
        if (err.body?.message) return err.body.message;
        if (err.message)       return err.message;
        return JSON.stringify(err);
    }
}