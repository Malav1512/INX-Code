import { LightningElement, api, track } from 'lwc';

export default class KbSubDocuments extends LightningElement {
    @api title = '';
    @api subtitle = '';
    @api documents = [];

    @track searchTerm = '';
    @track currentPage = 1;
    pageSize = 10;

    get hasRawDocuments() {
        return this.documents && this.documents.length > 0;
    }

    get formattedDocuments() {
        if (!this.documents) return [];
        return this.documents.map(doc => {
            return {
                ...doc,
                formattedDate: this.formatDate(doc.formattedDate || doc.date)
            };
        });
    }

    get filteredDocs() {
        const query = this.searchTerm ? this.searchTerm.toLowerCase().trim() : '';
        const docs = this.formattedDocuments;
        if (!query) {
            return docs;
        }
        return docs.filter(doc => 
            doc.title && doc.title.toLowerCase().includes(query)
        );
    }

    get hasDocs() {
        return this.filteredDocs && this.filteredDocs.length > 0;
    }

    get totalPages() {
        return Math.ceil(this.filteredDocs.length / this.pageSize);
    }

    get isFirstPage() {
        return this.currentPage === 1;
    }

    get isLastPage() {
        return this.currentPage === this.totalPages;
    }

    get pagedDocs() {
        const startIndex = (this.currentPage - 1) * this.pageSize;
        return this.filteredDocs.slice(startIndex, startIndex + this.pageSize);
    }

    get paginationPages() {
        const pages = [];
        for (let i = 1; i <= this.totalPages; i++) {
            pages.push({
                num: i,
                className: i === this.currentPage ? 'v99_5992 active-page' : 'v99_5990'
            });
        }
        return pages;
    }

    get showPagination() {
        return this.totalPages > 1;
    }

    handlePageClick(event) {
        this.currentPage = parseInt(event.currentTarget.dataset.page, 10);
    }

    handlePrevPage() {
        if (this.currentPage > 1) {
            this.currentPage -= 1;
        }
    }

    handleNextPage() {
        if (this.currentPage < this.totalPages) {
            this.currentPage += 1;
        }
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
        this.currentPage = 1; // Reset to page 1 on search
    }

    handleBack() {
        this.dispatchEvent(new CustomEvent('back'));
    }

    handleDownload(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            const urlLower = url.toLowerCase().split('?')[0];
            const viewableExtensions = ['.pdf', '.png', '.jpg', '.jpeg', '.gif', '.svg', '.txt', '.html', '.htm'];
            const isViewable = viewableExtensions.some(ext => urlLower.endsWith(ext));

            if (isViewable) {
                window.open(url, '_blank');
            } else {
                // Trigger direct download without opening a blank tab
                const link = document.createElement('a');
                link.href = url;
                link.setAttribute('download', '');
                link.style.display = 'none';
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);
            }
        }
    }

    formatDate(dateVal) {
        if (!dateVal) return '';
        const dateStr = String(dateVal).trim();
        
        // Check if already in "5 August, 2024" format (day month, year)
        if (/^\d{1,2}\s+[A-Za-z]+,\s*\d{4}$/.test(dateStr)) {
            return dateStr;
        }

        // Check if in "August 5, 2024" format and convert directly to avoid TZ shifts
        const usFormatRegex = /^([A-Za-z]+)\s+(\d{1,2}),\s*(\d{4})$/;
        const match = dateStr.match(usFormatRegex);
        if (match) {
            return `${match[2]} ${match[1]}, ${match[3]}`;
        }

        try {
            const d = new Date(dateStr);
            if (isNaN(d.getTime())) return dateStr;
            
            // If dateStr contains 'T' or is YYYY-MM-DD, parse as UTC to avoid local timezone offset
            const isUtc = dateStr.includes('T') || /^\d{4}-\d{2}-\d{2}$/.test(dateStr);
            const day = isUtc ? d.getUTCDate() : d.getDate();
            const month = d.toLocaleDateString('en-US', { 
                timeZone: isUtc ? 'UTC' : undefined, 
                month: 'long' 
            });
            const year = isUtc ? d.getUTCFullYear() : d.getFullYear();
            
            return `${day} ${month}, ${year}`;
        } catch (e) {
            return dateStr;
        }
    }
}
