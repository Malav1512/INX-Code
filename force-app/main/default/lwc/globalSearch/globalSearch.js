import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import searchPortal from '@salesforce/apex/PartnerPortalController.searchPortal';

export default class GlobalSearch extends NavigationMixin(LightningElement) {
    _searchKey = '';
    @track isLoading = false;
    @track selectedCategory = 'all';

    @track customerResults = [];
    @track serverResults = [];
    @track ticketResults = [];
    @track kbResults = [];

    @api
    get searchKey() {
        return this._searchKey;
    }
    set searchKey(value) {
        if (value !== this._searchKey) {
            this._searchKey = value;
            this.performSearch(value);
        }
    }

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        if (pageRef && pageRef.state) {
            const query = pageRef.state.term || pageRef.state.searchKey || '';
            if (query && query !== this._searchKey) {
                this._searchKey = query;
                this.performSearch(query);
            }
        }
    }

    connectedCallback() {
        if (this._searchKey) {
            this.performSearch(this._searchKey);
        }
    }

    performSearch(searchTerm) {
        if (!searchTerm || searchTerm.trim().length < 2) {
            this.customerResults = [];
            this.serverResults = [];
            this.ticketResults = [];
            this.kbResults = [];
            this.isLoading = false;
            return;
        }

        this.isLoading = true;
        searchPortal({ searchTerm: searchTerm })
            .then(result => {
                this.processSearchResults(result);
                this.isLoading = false;
            })
            .catch(error => {
                console.error('Error during global search:', error);
                this.customerResults = [];
                this.serverResults = [];
                this.ticketResults = [];
                this.kbResults = [];
                this.isLoading = false;
            });
    }

    processSearchResults(results) {
        const customers = [];
        const servers = [];
        const tickets = [];
        const kb = [];

        if (results && results.length > 0) {
            results.forEach(res => {
                if (res.type === 'Customer') {
                    customers.push({
                        id: res.id,
                        name: res.title,
                        location: res.subtitle || 'Customer Account',
                        servers: res.secondaryInfo || ''
                    });
                } else if (res.type === 'Device' || res.type === 'Server') {
                    servers.push({
                        id: res.id,
                        name: res.title,
                        serial: res.subtitle || '',
                        customer: res.secondaryInfo || '',
                        resultType: res.type,
                        customerId: res.customerId || ''
                    });
                } else if (res.type === 'Case') {
                    tickets.push({
                        id: res.id,
                        subject: res.title,
                        caseNo: res.subtitle ? res.subtitle.replace('Case #', '') : '',
                        status: res.secondaryInfo || '',
                        priority: 'Medium'
                    });
                } else if (res.type === 'Knowledge') {
                    kb.push({
                        id: res.id,
                        title: res.title,
                        snippet: res.subtitle || 'Knowledge Article',
                        status: res.secondaryInfo || ''
                    });
                }
            });
        }

        this.customerResults = customers;
        this.serverResults = servers;
        this.ticketResults = tickets;
        this.kbResults = kb;
    }

    get totalResults() {
        return this.customerResults.length + this.serverResults.length + this.ticketResults.length + this.kbResults.length;
    }

    get hasResults() {
        return this.totalResults > 0;
    }

    get showCustomerSection() {
        return (this.selectedCategory === 'all' || this.selectedCategory === 'customers') && this.customerResults.length > 0;
    }

    get showServerSection() {
        return (this.selectedCategory === 'all' || this.selectedCategory === 'servers') && this.serverResults.length > 0;
    }

    get showTicketSection() {
        return (this.selectedCategory === 'all' || this.selectedCategory === 'tickets') && this.ticketResults.length > 0;
    }

    get showKbSection() {
        return (this.selectedCategory === 'all' || this.selectedCategory === 'kb') && this.kbResults.length > 0;
    }

    get allClass() {
        return this.selectedCategory === 'all' ? 'category-item active' : 'category-item';
    }
    get customersClass() {
        return this.selectedCategory === 'customers' ? 'category-item active' : 'category-item';
    }
    get serversClass() {
        return this.selectedCategory === 'servers' ? 'category-item active' : 'category-item';
    }
    get ticketsClass() {
        return this.selectedCategory === 'tickets' ? 'category-item active' : 'category-item';
    }
    get kbClass() {
        return this.selectedCategory === 'kb' ? 'category-item active' : 'category-item';
    }

    handleCategoryClick(event) {
        this.selectedCategory = event.currentTarget.dataset.category;
    }

    handleResultClick(event) {
        const id = event.currentTarget.dataset.id;
        const type = event.currentTarget.dataset.type;
        const accountId = event.currentTarget.dataset.accountId || '';

        let pageName = 'Home';
        let statePayload = {};

        if (type === 'Case') {
            pageName = 'Case_Detail__c';
            statePayload = { c__caseId: id };
        } else if (type === 'Customer') {
            pageName = 'Customer_Detail__c';
            statePayload = { id: id };
        } else if (type === 'Server' || type === 'Device') {
            pageName = 'Customer_Detail__c';
            if (accountId) {
                statePayload = { id: accountId, c__tab: 'servers' };
            } else {
                // Fallback: look up customerId from the cached server results
                const serverItem = this.serverResults.find(s => s.id === id);
                if (serverItem && serverItem.customerId) {
                    statePayload = { id: serverItem.customerId, c__tab: 'servers' };
                } else {
                    console.warn('Server result has no associated customer account:', id);
                    return;
                }
            }
        } else if (type === 'Knowledge') {
            const kbItem = this.kbResults.find(k => k.id === id);
            pageName = 'Knowledge_Management__c';
            statePayload = { c__tab: kbItem && kbItem.tab ? kbItem.tab : 'policies' };
        } else if (type === 'License') {
            pageName = 'License_History__c';
        }

        if (!pageName || pageName === 'Home') {
            console.warn('Unhandled search result type for navigation:', type);
            return;
        }

        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: pageName
            },
            state: statePayload
        });
    }
}