import { CurrentPageReference } from 'lightning/navigation';
import { NavigationMixin } from 'lightning/navigation';
import { LightningElement, wire, api } from 'lwc';

export default class BrowseCatalogLWC extends NavigationMixin(LightningElement) {
    @api recordId; 

    openCatalogFlag = false;
    sourceOppId;
   
    @wire(CurrentPageReference)
    getStateParams(pageRef) {
        if (pageRef && pageRef.state) {
            const openCatalogParam = pageRef.state.c__openCatalog;
            const oppIdParam = pageRef.state.c__sourceOppId;

            if (openCatalogParam !== undefined) {
                this.openCatalogFlag = openCatalogParam === true || openCatalogParam === 'true';
            }

            if (oppIdParam) {
                this.sourceOppId = oppIdParam;
            }

            console.log('Modal Triggered:', this.openCatalogFlag);
            console.log('Source Opportunity Id:', this.sourceOppId);
        }
    }

    get inputVariables() {
        return [
            {
                name: 'objectApiName',
                type: 'String',
                value: 'Quote'
            },
            {
                name: 'recordId',
                type: 'String',
                value: this.recordId
            }
            
        ];
    }
    // Close modal manually
    closeModal() {
        this.openCatalogFlag = false;

        // Clean URL state (removes c__ params from URL)
        if (window.history && window.history.pushState) {
            const cleanUrl = window.location.pathname + window.location.hash.split('?')[0];
            window.history.replaceState({}, '', cleanUrl);
        }
        
        // Redirect to the source Opportunity record if available
        if (this.sourceOppId) {
            
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.sourceOppId,
                    actionName: 'view' 
                },
                state: {
                    c__reload: 'true' 
                }
            });
        }
        
    }

    //Auto-close modal when flow finishes
    handleFlowStatusChange(event) {
        if (event.detail.status === 'FINISHED' || event.detail.status === 'ERROR') {
            setTimeout(() => {
                this.closeModal();
            }, 1000); 
        }
    }
}