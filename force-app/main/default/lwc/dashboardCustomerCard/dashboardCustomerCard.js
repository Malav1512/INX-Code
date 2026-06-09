import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class DashboardCustomerCard extends NavigationMixin(LightningElement) {
    @api customer = {
        name: 'TechCorp Industries',
        id: 'CUST-001',
        location: 'San Francisco, CA',
        email: 'michael.j@techcorp.com',
        servers: '5',
        licenses: '10',
        cases: '1'
    };

    get hasCases() {
        return this.customer.cases && parseInt(this.customer.cases, 10) > 0;
    }

    handleCardClick() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Customer_Detail__c'
            },
            state: {
                id: this.customer.id
            }
        });
    }
}
