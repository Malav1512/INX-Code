import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getPortalDashboardStats from '@salesforce/apex/PartnerPortalDashboardController.getPortalDashboardStats';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';
import Id from '@salesforce/user/Id';
import { getRecord } from 'lightning/uiRecordApi';
import NAME_FIELD from '@salesforce/schema/User.Name';
import isGuest from '@salesforce/user/isGuest';
import cmTotalServerIcon from '@salesforce/resourceUrl/cmTotalServerIcon';
import activelicenses_icon from '@salesforce/resourceUrl/activelicenses_icon';
import cmOpenTicketIcon from '@salesforce/resourceUrl/cmOpenTicketIcon';
import resolvedCase from '@salesforce/resourceUrl/resolvedCase';
import addIcon from '@salesforce/resourceUrl/addIcon';
import ticketActiveIcon from '@salesforce/resourceUrl/ticketActiveIcon';
import ticketNormalIcon from '@salesforce/resourceUrl/ticketNormalIcon';
import serverNormalIcon from '@salesforce/resourceUrl/serverNormalIcon';
import serverActiveIcon from '@salesforce/resourceUrl/serverActiveIcon';

export default class InvixiumDashboard extends NavigationMixin(LightningElement) {
    cmTotalServerIcon = cmTotalServerIcon;
    activelicenses_icon = activelicenses_icon;
    cmOpenTicketIcon = cmOpenTicketIcon;
    resolvedCase = resolvedCase;
    addIcon = addIcon;
    ticketActiveIcon = ticketActiveIcon;
    ticketNormalIcon = ticketNormalIcon;
    serverNormalIcon = serverNormalIcon;
    serverActiveIcon = serverActiveIcon;

    @track stats = [];
    @track isEndUser = false;
    @track isLoaded = false;
    @track endUserData = { tickets: [], licenses: [], servers: [] };
    @track activeSubTab = 'tickets';
    @track userName = 'Partner User';
    @track showFeedbackModal = false;
    @track pendingFeedbackCaseNumber = null;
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

    wiredStatsResult;
    wiredEndUserDataResult;

    @wire(getPortalDashboardStats)
    wiredStats(result) {
        this.wiredStatsResult = result;
        if (result.data) {
            this.stats = result.data;
        } else if (result.error) {
            console.error('Error fetching portal stats:', result.error);
        }
    }

    @wire(getEndUserDashboardData)
    wiredEndUserData(result) {
        this.wiredEndUserDataResult = result;
        if (result.data) {
            this.endUserData = result.data;
            this.isEndUser = result.data.isEndUser;
            this.isLoaded = true;
        } else if (result.error) {
            console.error('Error fetching end user dashboard data:', result.error);
            this.isLoaded = true;
        }
    }

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        if (this.wiredStatsResult) {
            refreshApex(this.wiredStatsResult).catch(err => console.error('Error refreshing dashboard stats:', err));
        }
        if (this.wiredEndUserDataResult) {
            refreshApex(this.wiredEndUserDataResult).catch(err => console.error('Error refreshing end user dashboard data:', err));
        }
    }

    get showTicketsTab() { return this.activeSubTab === 'tickets'; }
    get showLicensesTab() { return this.activeSubTab === 'licenses'; }
    get showServersTab() { return this.activeSubTab === 'servers'; }

    get ticketsClass() { return this.activeSubTab === 'tickets' ? 'sub-tab active' : 'sub-tab'; }
    get licensesClass() { return this.activeSubTab === 'licenses' ? 'sub-tab active' : 'sub-tab'; }
    get serversClass() { return this.activeSubTab === 'servers' ? 'sub-tab active' : 'sub-tab'; }

    get ticketIcon() {
        return this.activeSubTab === 'tickets' ? this.ticketActiveIcon : this.ticketNormalIcon;
    }

    get serverIcon() {
        return this.activeSubTab === 'servers' ? this.serverActiveIcon : this.serverNormalIcon;
    }

    connectedCallback() {
        // Listen for feedback modal trigger from dashboardHeader (sibling component)
        this._feedbackHandler = (event) => {
            const caseNumber = event.detail && event.detail.caseNumber;
            if (caseNumber) {
                this.pendingFeedbackCaseNumber = caseNumber;
                this.showFeedbackModal = true;
            }
        };
        document.addEventListener('showfeedbackmodal', this._feedbackHandler);
    }

    disconnectedCallback() {
        if (this._feedbackHandler) {
            document.removeEventListener('showfeedbackmodal', this._feedbackHandler);
        }
    }

    handleTabClick(event) {
        this.activeSubTab = event.currentTarget.dataset.tab;
    }

    handleAddCustomer() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Add_Customer__c'
            },
            state: {
                c__source: 'Home'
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


    handleFeedbackClose() {
        sessionStorage.setItem('feedbackModalDismissed', 'true');
        this.showFeedbackModal = false;
        this.pendingFeedbackCaseNumber = null;
    }
}