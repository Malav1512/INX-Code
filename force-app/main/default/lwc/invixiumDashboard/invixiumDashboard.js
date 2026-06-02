import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getPortalDashboardStats from '@salesforce/apex/PartnerPortalDashboardController.getPortalDashboardStats';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';
import Id from '@salesforce/user/Id';
import { getRecord } from 'lightning/uiRecordApi';
import NAME_FIELD from '@salesforce/schema/User.Name';
import isGuest from '@salesforce/user/isGuest';

export default class InvixiumDashboard extends NavigationMixin(LightningElement) {
    @track stats = [];
    @track isEndUser = false;
    @track isLoaded = false;
    @track endUserData = { tickets: [], licenses: [], servers: [] };
    @track activeSubTab = 'tickets';
    @track userName = 'Partner User';
    isGuestUser = isGuest;

    userId = Id;

    @wire(getRecord, { recordId: '$userId', fields: [NAME_FIELD] })
    wiredUser({ error, data }) {
        if (data) {
            this.userName = data.fields.Name.value;
        } else if (error) {
            console.error('Error fetching user info:', error);
        }
    }

    @wire(getPortalDashboardStats)
    wiredStats({ error, data }) {
        if (data) {
            this.stats = data;
        } else if (error) {
            console.error('Error fetching portal stats:', error);
        }
    }

    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.endUserData = data;
            this.isEndUser = data.isEndUser;
            this.isLoaded = true;
        } else if (error) {
            console.error('Error fetching end user dashboard data:', error);
            this.isLoaded = true;
        }
    }

    get showTicketsTab() { return this.activeSubTab === 'tickets'; }
    get showLicensesTab() { return this.activeSubTab === 'licenses'; }
    get showServersTab() { return this.activeSubTab === 'servers'; }

    get ticketsClass() { return this.activeSubTab === 'tickets' ? 'sub-tab active' : 'sub-tab'; }
    get licensesClass() { return this.activeSubTab === 'licenses' ? 'sub-tab active' : 'sub-tab'; }
    get serversClass() { return this.activeSubTab === 'servers' ? 'sub-tab active' : 'sub-tab'; }

    handleTabClick(event) {
        this.activeSubTab = event.currentTarget.dataset.tab;
    }

    handleAddCustomer() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Add_Customer__c'
            }
        });
    }

    handleNewTicket() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Create_Case__c'
            }
        });
    }

    handleViewTicket(event) {
        const ticketId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Detail__c'
            },
            state: {
                c__caseId: ticketId
            }
        });
    }
}
