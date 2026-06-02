import { LightningElement, api, track } from 'lwc';

const ICON_MAP = {
    'user': 'utility:user',
    'devices': 'utility:phone_portrait',
    'config': 'utility:settings',
    'logs': 'utility:note',
    'tools': 'utility:wrench',
    'sync': 'utility:sync',
    'smart card': 'utility:custom_apps',
    'translate': 'utility:world',
    'report': 'utility:chart',
    'general': 'utility:file',
    'faqs': 'utility:question',
    'link': 'utility:link',
    'convert': 'utility:change_record_type',
    'ixm time': 'utility:clock',
    'health': 'utility:activity'
};

export default class KbFeatureDescriptions extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    @track searchTerm = '';

    get displayTitle() {
        return this.paneTitle || 'Feature Descriptions';
    }

    get displayDescription() {
        return this.paneDescription !== undefined ? this.paneDescription : "Rather than one large user manual, Invixium has created Feature Description Documents (FDDs) on individual hardware and software features. They are broken down into specific functions, so it is easy for you to find what you are looking for. If there are any additional features you require a FDD for, contact Invixium's Technical Services team, support@invixium.com.";
    }

    get isDefaultDescription() {
        return !this.paneDescription;
    }
    @track searchKey = '';
    @track expandedSections = {};

    delayTimeout;

    get filteredFddList() {
        const query = this.searchKey.toLowerCase();
        
        // Group articles by category lookup Id
        const articlesByCategory = {};
        this.articles.forEach(art => {
            // Search filter
            const matchesQuery = !query || 
                (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                (art.Content__c && art.Content__c.toLowerCase().includes(query)) ||
                (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

            if (!matchesQuery) return;

            const catId = art.Category__c || 'unassigned';
            if (!articlesByCategory[catId]) {
                articlesByCategory[catId] = [];
            }
            
            // Format date helper
            let formattedDate = '';
            if (art.Release_Date__c) {
                formattedDate = art.Release_Date__c;
            } else if (art.LastModifiedDate) {
                formattedDate = new Date(art.LastModifiedDate).toLocaleDateString('en-US', {
                    year: 'numeric',
                    month: 'short',
                    day: 'numeric'
                });
            }

            const titleStr = art.Title__c || '';
            const matchedIcon = ICON_MAP[titleStr.toLowerCase().trim()] || art.Thumbnail_URL__c || 'utility:file';

            articlesByCategory[catId].push({
                id: art.Id,
                title: titleStr,
                desc: art.Subtitle__c || art.Summary__c || '',
                size: art.File_Size__c || 'N/A',
                date: formattedDate,
                fileUrl: art.File_URL__c || art.External_Link__c || '#',
                icon: matchedIcon
            });
        });

        // Map category records to FDD sections
        const sections = this.categories.map(cat => {
            const docs = articlesByCategory[cat.Id] || [];
            
            // Auto expand the first few sections if not explicitly toggled
            if (this.expandedSections[cat.Id] === undefined) {
                this.expandedSections[cat.Id] = true; // default expand
            }

            const isOpen = this.expandedSections[cat.Id];

            return {
                id: cat.Id,
                category: cat.Name,
                docs: docs,
                hasDocs: docs.length > 0,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
            };
        });

        // Include unassigned articles if any exist
        if (articlesByCategory['unassigned']) {
            const docs = articlesByCategory['unassigned'];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const isOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'General Feature Descriptions',
                docs: docs,
                hasDocs: true,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
            });
        }

        return sections.filter(sec => sec.hasDocs);
    }

    get hasFdd() {
        return this.filteredFddList.length > 0;
    }

    toggleSection(event) {
        const sectionId = event.currentTarget.dataset.section;
        this.expandedSections = {
            ...this.expandedSections,
            [sectionId]: !this.expandedSections[sectionId]
        };
    }

    handleSearchKeyChange(event) {
        this.searchTerm = event.target.value;
        window.clearTimeout(this.delayTimeout);
        this.delayTimeout = setTimeout(() => {
            this.searchKey = this.searchTerm;
        }, 300);
    }

    handleDownload(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            window.open(url, '_blank');
        }
    }
}
