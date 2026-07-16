import { LightningElement, api } from 'lwc';
import getSyncQuote from '@salesforce/apex/QuoteHelper.getSyncQuote';
import { NavigationMixin } from 'lightning/navigation';

export default class AddProductRedirect extends NavigationMixin(LightningElement) {
    @api recordId;

handleInit() {
   if(!this.recordId) {
      console.log('recordId not yet loaded...');
      return;
   }

   this.navigateToQuote();
}

connectedCallback() {
   setTimeout(() => this.handleInit(), 0);
}

    // navigateToQuote() {
    //     getSyncQuote({ oppId: this.recordId })
    //         .then((quoteId) => {
    //             // this[NavigationMixin.Navigate]({
    //             //     type: 'standard__recordPage',
    //             //     attributes: {
    //             //         recordId: quoteId,
    //             //         objectApiName: 'Quote',
    //             //         actionName: 'view'
    //             //     },
    //             //     state: {
    //             //         sourceOppId: this.recordId   // 👈 variable passed here
    //             //     }
    //             // });
    //              this[NavigationMixin.Navigate]({
    //                 type: 'standard__webPage',
    //                 attributes: {
    //                     url: `/lightning/r/Quote/${quoteId}/view?c__openCatalog=true&c__sourceOppId=${this.recordId}`
    //                 }
    //             });

    //         })
    //         .catch((error) => {
    //             console.error('Error finding Sync Quote:', error);
    //         });
    // }
    navigateToQuote() {
    getSyncQuote({ oppId: this.recordId })
        .then((quoteId) => {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: quoteId,
                    objectApiName: 'Quote',
                    actionName: 'view'
                },
                state: {
                    c__openCatalog: true,           // Auto-prefixed correctly
                    c__sourceOppId: this.recordId
                }
            });
        })
        .catch((error) => {
            console.error('Error finding Sync Quote:', error);
        });
}

}